
import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ConflictException,
} from "@nestjs/common";
import { PrismaService } from "../prisma/prisma.service";
import { Prisma } from "../generated/prisma/client";
import { CreateStudySessionDto } from "./dto/create-study-session.dto";
import { SubmitAnswerDto } from "./dto/submit-answer.dto";
import { calculateSpacedRepetition } from "./spaced-repetition";

type TranslationCandidate = {
  id: number;
  meaningId: number;
  translationRu: string;
  meaning: {
    word: {
      english: string;
    };
  };
};

function shuffle<T>(items: T[]): T[] {
  const result = [...items];

  for (let i = result.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [result[i], result[j]] = [result[j], result[i]];
  }

  return result;
}

@Injectable()
export class StudySessionsService {
  constructor(private readonly prisma: PrismaService) {}


  async create(userId: number, dto: CreateStudySessionDto) {
    const now = new Date();
  
    // 1. Получаем активные значения из личного списка.
    const selectedMeanings = await this.prisma.userStudyWord.findMany({
      where: {
        userId,
        removedAt: null,
        meaning: {
          ownerId: null,
          deletedAt: null,
          isPublished: true,
          word: {
            source: "CATALOG",
          },
          translations: {
            some: {},
          },
        },
      },
      select: {
        meaningId: true,
      },
    });
  
    if (selectedMeanings.length === 0) {
      throw new BadRequestException(
        "Add words with translations to your study list before starting a lesson",
      );
    }
  
    const selectedMeaningIds = selectedMeanings.map(
      (item) => item.meaningId,
    );
  
    // 2. Получаем значения с переводами и прогрессом.
    const meanings = await this.prisma.wordMeaning.findMany({
      where: {
        id: { in: selectedMeaningIds },
        ownerId: null,
        deletedAt: null,
        isPublished: true,
        word: {
          source: "CATALOG",
        },
        translations: {
          some: {},
        },
      },
      include: {
        word: {
          select: {
            english: true,
          },
        },
        translations: {
          orderBy: { isPreferred: "desc" },
        },
        userProgress: {
          where: { userId },
          select: {
            nextReviewAt: true,
          },
        },
      },
    });
  
    // 3. Определяем максимальное количество вопросов.
    const questionCount = Math.min(
      Math.max(dto.questionCount ?? 10, 1),
      20,
    );
  
    // 4. Выбираем слова, срок повторения которых уже наступил.
    // Сюда входят как изучаемые, так и выученные слова.
    const dueMeanings = meanings.filter((meaning) =>
      meaning.userProgress.some(
        (progress) =>
          progress.nextReviewAt !== null &&
          progress.nextReviewAt <= now,
      ),
    );
  
    // 5. Отдельно получаем совершенно новые слова.
    const newMeanings = meanings.filter(
      (meaning) => meaning.userProgress.length === 0,
    );
  
    // 6. Сначала добавляем слова для повторения, затем новые.
    // Слова, срок повторения которых ещё не наступил,
    // в урок не попадают.
    const questions = [
      ...shuffle(dueMeanings),
      ...shuffle(newMeanings),
    ].slice(0, questionCount);
  
    // Если нет новых и ожидающих повторения слов,
    // не создаём пустой урок.
    if (questions.length === 0) {
      throw new BadRequestException(
        "All words have been reviewed. Come back when your next review is due or add new words.",
      );
    }
  
    // 7. Считаем количество новых значений.
    const newWordCount = questions.filter(
      (meaning) => meaning.userProgress.length === 0,
    ).length;
  
    // 8. Получаем переводы для неправильных вариантов.
    // Используем только публичные значения каталога.
  
    const allTranslations =
      await this.prisma.wordTranslation.findMany({
        where: {
          meaning: {
            ownerId: null,
            deletedAt: null,
            isPublished: true,
            word: {
              source: "CATALOG",
            },
          },
        },
        select: {
          id: true,
          meaningId: true,
          translationRu: true,
          meaning: {
            select: {
              word: {
                select: {
                  english: true,
                },
              },
            },
          },
        },
      });

    // 9. Создаём урок и вопросы в одной транзакции.
    const session = await this.prisma.$transaction(async (tx) => {
      const createdSession = await tx.studySession.create({
        data: {
          userId,
          questionCount: questions.length,
          newWordCount,
        },
      });

      for (const [index, meaning] of questions.entries()) {
        const correctTranslation = meaning.translations[0];

        const seenTexts = new Set<string>([
          correctTranslation.translationRu,
        ]);

        const distractors: TranslationCandidate[] = [];

        const currentEnglishWord = meaning.word.english
          .trim()
          .toLowerCase();

        for (const candidate of shuffle(allTranslations)) {
          // Исключаем все значения текущего английского слова.
          const candidateEnglishWord = candidate.meaning.word.english
            .trim()
            .toLowerCase();

          if (candidateEnglishWord === currentEnglishWord) continue;

          // Исключаем повторяющиеся русские переводы.
          if (seenTexts.has(candidate.translationRu)) continue;

          seenTexts.add(candidate.translationRu);
          distractors.push(candidate);

          if (distractors.length === 3) break;
        }

        const options = shuffle([
          {
            meaningId: meaning.id,
            translationId: correctTranslation.id,
            translationTextSnapshot: correctTranslation.translationRu,
          },
          ...distractors.map((item) => ({
            meaningId: item.meaningId,
            translationId: item.id,
            translationTextSnapshot: item.translationRu,
          })),
        ]);

        await tx.studySessionQuestion.create({
          data: {
            session: {
              connect: { id: createdSession.id },
            },
            meaning: {
              connect: { id: meaning.id },
            },
            sortOrder: index + 1,
            options: {
              create: options.map((option, optionIndex) => ({
                meaning: {
                  connect: { id: option.meaningId },
                },
                translation: {
                  connect: { id: option.translationId },
                },
                translationTextSnapshot: option.translationTextSnapshot,
                sortOrder: optionIndex + 1,
              })),
            },
          },
        });
      }

      return createdSession;
    });

    return this.findOne(userId, session.id);
  }

  async findAll(userId: number) {
    const sessions = await this.prisma.studySession.findMany({
      where: { userId },
      orderBy: { startedAt: "desc" },
      select: {
        id: true,
        status: true,
        questionCount: true,
        newWordCount: true,
        startedAt: true,
        completedAt: true,
        questions: {
          select: {
            attempts: {
              where: { userId },
              select: {
                isCorrect: true,
                selectedOptionId: true,
              },
            },
          },
        },
      },
    });

    return sessions.map((session) => {
      const attempts = session.questions.flatMap(
        (question) => question.attempts,
      );

      const answeredAttempts = attempts.filter(
        (attempt) => attempt.selectedOptionId !== null,
      );
      
      const skippedCount = attempts.filter(
        (attempt) => attempt.selectedOptionId === null,
      ).length;
      
      const answeredCount = answeredAttempts.length;
      
      const correctCount = answeredAttempts.filter(
        (attempt) => attempt.isCorrect,
      ).length;
      
      const incorrectCount = answeredCount - correctCount;
      
      return {
        id: session.id.toString(),
        status: session.status,
        questionCount: session.questionCount,
        newWordCount: session.newWordCount,
        startedAt: session.startedAt,
        completedAt: session.completedAt,
        answeredCount,
        correctCount,
        incorrectCount,
        skippedCount,
        unansweredCount: Math.max(
          0,
          session.questionCount - answeredCount - skippedCount,
        ),
        accuracy:
          answeredCount > 0
            ? Math.round((correctCount / answeredCount) * 100)
            : 0,
      };
    });
  }

  
  async getStats(userId: number) {
    const now = new Date();

    const [
      totalSessions,
      completedSessions,
      inProgressSessions,
      answeredCount,
      correctCount,
      studyWordsCount,
      learnedWordsCount,
      dueWordsCount,
    ] = await Promise.all([
      this.prisma.studySession.count({
        where: { userId },
      }),

      this.prisma.studySession.count({
        where: {
          userId,
          status: "COMPLETED",
        },
      }),

      this.prisma.studySession.count({
        where: {
          userId,
          status: "IN_PROGRESS",
        },
      }),

      this.prisma.answerAttempt.count({
        where: {
          userId,
          selectedOptionId: { not: null },
        },
      }),
      
      this.prisma.answerAttempt.count({
        where: {
          userId,
          selectedOptionId: { not: null },
          isCorrect: true,
        },
      }),

      this.prisma.userStudyWord.count({
        where: {
          userId,
          removedAt: null,
          meaning: {
            deletedAt: null,
            isPublished: true,
          },
        },
      }),

      this.prisma.userStudyWord.count({
        where: {
          userId,
          removedAt: null,
          meaning: {
            deletedAt: null,
            isPublished: true,
            userProgress: {
              some: {
                userId,
                learnedAt: { not: null },
              },
            },
          },
        },
      }),

      this.prisma.userStudyWord.count({
        where: {
          userId,
          removedAt: null,
          meaning: {
            deletedAt: null,
            isPublished: true,
            userProgress: {
              some: {
                userId,
                nextReviewAt: { lte: now },
              },
            },
          },
        },
      }),
    ]);

    const incorrectCount = answeredCount - correctCount;

    return {
      totalSessions,
      completedSessions,
      inProgressSessions,
      answeredCount,
      correctCount,
      incorrectCount,
      accuracy:
        answeredCount > 0
          ? Math.round((correctCount / answeredCount) * 100)
          : 0,
      studyWordsCount,
      learnedWordsCount,
      dueWordsCount,
    };
  }

  async skipUnavailable(userId: number, sessionId: bigint) {
    return this.prisma.$transaction(async (tx) => {
      const session = await tx.studySession.findFirst({
        where: {
          id: sessionId,
          userId,
        },
        select: {
          id: true,
          status: true,
        },
      });
  
      if (!session) {
        throw new NotFoundException("Study session not found");
      }
  
      if (session.status !== "IN_PROGRESS") {
        throw new ConflictException(
          "Cannot skip questions in a completed session",
        );
      }
  
      const now = new Date();
  
      // Находим вопросы, на которые пользователь ещё не отвечал.
      const unansweredQuestions =
        await tx.studySessionQuestion.findMany({
          where: {
            sessionId: session.id,
            attempts: {
              none: { userId },
            },
          },
          select: {
            id: true,
            meaningId: true,
          },
        });
  
      if (unansweredQuestions.length === 0) {
        return { skippedCount: 0 };
      }
  
      const meaningIds = unansweredQuestions.map(
        (question) => question.meaningId,
      );
  
      // Находим слова, срок повторения которых ещё не наступил.
      const unavailableProgress = await tx.userWordProgress.findMany({
        where: {
          userId,
          meaningId: { in: meaningIds },
          nextReviewAt: { gt: now },
        },
        select: {
          meaningId: true,
        },
      });
  
      const unavailableMeaningIds = new Set(
        unavailableProgress.map((progress) => progress.meaningId),
      );
  
      const questionsToSkip = unansweredQuestions.filter(
        (question) => unavailableMeaningIds.has(question.meaningId),
      );
  
      if (questionsToSkip.length === 0) {
        return { skippedCount: 0 };
      }
  
      const result = await tx.answerAttempt.createMany({
        data: questionsToSkip.map((question) => ({
          userId,
          questionId: question.id,
          selectedOptionId: null,
          isCorrect: false,
        })),
        skipDuplicates: true,
      });
  
      return {
        skippedCount: result.count,
      };
    });
  }

  async findOne(userId: number, sessionId: bigint) {
    const session = await this.prisma.studySession.findFirst({
      where: {
        id: sessionId,
        userId,
      },
      select: {
        id: true,
        status: true,
        questionCount: true,
        newWordCount: true,
        startedAt: true,
        completedAt: true,
        questions: {
          orderBy: { sortOrder: "asc" },
          select: {
            id: true,
            meaningId: true,
            sortOrder: true,
            meaning: {
              select: {
                partOfSpeech: true,
                cefrLevel: true,
                word: {
                  select: {
                    english: true,
                  },
                },
              },
            },
            options: {
              orderBy: { sortOrder: "asc" },
              select: {
                id: true,
                translationTextSnapshot: true,
                sortOrder: true,
              },
            },
            attempts: {
              where: { userId },
              select: {
                selectedOptionId: true,
                isCorrect: true,
                answeredAt: true,
              },
            },
          },
        },
      },
    });

    if (!session) {
      throw new NotFoundException("Study session not found");
    }

    return {
      ...session,
      id: session.id.toString(),
      questions: session.questions.map((question) => {
        const attempt = question.attempts[0];

        return {
          id: question.id.toString(),
          meaningId: question.meaningId,
          sortOrder: question.sortOrder,
          word: {
            english: question.meaning.word.english,
            partOfSpeech: question.meaning.partOfSpeech,
            cefrLevel: question.meaning.cefrLevel,
          },
          options: question.options.map((option) => ({
            ...option,
            id: option.id.toString(),
          })),
          answer: attempt
            ? {
                selectedOptionId:
                  attempt.selectedOptionId?.toString() ?? null,
                isCorrect: attempt.isCorrect,
                answeredAt: attempt.answeredAt,
              }
            : null,
        };
      }),
    };
  }

  async submitAnswer(
    userId: number,
    sessionId: bigint,
    dto: SubmitAnswerDto,
  ) {
    const questionId = BigInt(dto.questionId);
    const selectedOptionId = BigInt(dto.selectedOptionId);

    return this.prisma.$transaction(async (tx) => {
      // 1. Проверяем владельца и статус урока.
      const session = await tx.studySession.findFirst({
        where: {
          id: sessionId,
          userId,
        },
        select: {
          id: true,
          status: true,
        },
      });

      if (!session) {
        throw new NotFoundException("Study session not found");
      }

      if (session.status !== "IN_PROGRESS") {
        throw new ConflictException(
          "Cannot answer questions in a completed session",
        );
      }

      // 2. Проверяем, что вопрос входит в этот урок.
      const question = await tx.studySessionQuestion.findFirst({
        where: {
          id: questionId,
          sessionId: session.id,
        },
        include: {
          options: {
            select: {
              id: true,
              meaningId: true,
              translationTextSnapshot: true,
            },
          },
        },
      });

      if (!question) {
        throw new NotFoundException(
          "Question not found in this study session",
        );
      }

      // 3. Запрещаем повторный ответ.
      const existingAttempt = await tx.answerAttempt.findFirst({
        where: {
          userId,
          questionId: question.id,
        },
        select: {
          id: true,
        },
      });

      if (existingAttempt) {
        throw new ConflictException(
          "You have already answered this question",
        );
      }

      // 4. Проверяем принадлежность выбранного варианта вопросу.
      const selectedOption = question.options.find(
        (option) => option.id === selectedOptionId,
      );

      if (!selectedOption) {
        throw new BadRequestException(
          "Selected option does not belong to this question",
        );
      }

      // 5. Сервер определяет правильность ответа по meaningId.
      const isCorrect =
        selectedOption.meaningId === question.meaningId;

      const now = new Date();

      // 6. Получаем текущий прогресс значения.
      const currentProgress = await tx.userWordProgress.findUnique({
        where: {
          userId_meaningId: {
            userId,
            meaningId: question.meaningId,
          },
        },
      });

      // 6.1. Если слово ещё не пора повторять, автоматически пропускаем вопрос.
      if (
        currentProgress?.nextReviewAt &&
        currentProgress.nextReviewAt > now
      ) {
        await tx.answerAttempt.create({
          data: {
            userId,
            questionId: question.id,
            selectedOptionId: null,
            isCorrect: false,
            responseTimeMs: dto.responseTimeMs,
          },
        });

        return {
          questionId: question.id.toString(),
          isSkipped: true,
          isCorrect: null,
          selectedOption: null,
          correctOption: null,
          progress: null,
        };
      }

      const easeFactor = currentProgress?.easeFactor ?? 2.5;

      const {
        repetitions,
        intervalDays,
        consecutiveCorrect,
        nextReviewAt,
        learnedAt,
      } = calculateSpacedRepetition({
        isCorrect,
        currentRepetitions: currentProgress?.repetitions ?? 0,
        currentConsecutiveCorrect:
          currentProgress?.consecutiveCorrect ?? 0,
        currentLearnedAt: currentProgress?.learnedAt ?? null,
        now,
      });

      // 7. Сохраняем ответ и обновляем прогресс.
      try {
        await tx.answerAttempt.create({
          data: {
            userId,
            questionId: question.id,
            selectedOptionId: selectedOption.id,
            isCorrect,
            responseTimeMs: dto.responseTimeMs,
          },
        });
      } catch (error) {
        if (
          error instanceof Prisma.PrismaClientKnownRequestError &&
          error.code === "P2002"
        ) {
          throw new ConflictException(
            "You have already answered this question",
          );
        }

        throw error;
      }

      const progress = await tx.userWordProgress.upsert({
        where: {
          userId_meaningId: {
            userId,
            meaningId: question.meaningId,
          },
        },
        create: {
          userId,
          meaningId: question.meaningId,
          correctCount: isCorrect ? 1 : 0,
          incorrectCount: isCorrect ? 0 : 1,
          consecutiveCorrect,
          repetitions,
          intervalDays,
          easeFactor,
          lastReviewedAt: now,
          nextReviewAt,
          learnedAt,
        },
        update: {
          correctCount: { increment: isCorrect ? 1 : 0 },
          incorrectCount: { increment: isCorrect ? 0 : 1 },
          consecutiveCorrect,
          repetitions,
          intervalDays,
          lastReviewedAt: now,
          nextReviewAt,
          learnedAt,
        },
      });

      // 8. Находим правильный вариант ответа.
      const correctOption = question.options.find(
        (option) => option.meaningId === question.meaningId,
      );

      return {
        questionId: question.id.toString(),
        isCorrect,
        selectedOption: {
          id: selectedOption.id.toString(),
          translationTextSnapshot:
            selectedOption.translationTextSnapshot,
        },
        correctOption: correctOption
          ? {
              id: correctOption.id.toString(),
              translationTextSnapshot:
                correctOption.translationTextSnapshot,
            }
          : null,
        progress: {
          correctCount: progress.correctCount,
          incorrectCount: progress.incorrectCount,
          consecutiveCorrect: progress.consecutiveCorrect,
          repetitions: progress.repetitions,
          intervalDays: progress.intervalDays,
          nextReviewAt: progress.nextReviewAt,
        },
      };
    });
  }

  async complete(userId: number, sessionId: bigint) {
    return this.prisma.$transaction(async (tx) => {
      const session = await tx.studySession.findFirst({
        where: {
          id: sessionId,
          userId,
        },
        select: {
          id: true,
          status: true,
        },
      });

      if (!session) {
        throw new NotFoundException("Study session not found");
      }

      if (session.status !== "IN_PROGRESS") {
        throw new ConflictException(
          "Study session has already been completed",
        );
      }

      const attempts = await tx.answerAttempt.findMany({
        where: {
          userId,
          question: {
            sessionId: session.id,
          },
        },
        select: {
          isCorrect: true,
          selectedOptionId: true,
        },
      });

      const answeredAttempts = attempts.filter(
        (attempt) => attempt.selectedOptionId !== null,
      );
      
      const skippedCount = attempts.filter(
        (attempt) => attempt.selectedOptionId === null,
      ).length;
      
      const answeredCount = answeredAttempts.length;
      
      const correctCount = answeredAttempts.filter(
        (attempt) => attempt.isCorrect,
      ).length;
      
      const incorrectCount = answeredCount - correctCount;

      const completedAt = new Date();

      const updateResult = await tx.studySession.updateMany({
        where: {
          id: session.id,
          userId,
          status: "IN_PROGRESS",
        },
        data: {
          status: "COMPLETED",
          completedAt,
        },
      });

      if (updateResult.count !== 1) {
        throw new ConflictException(
          "Study session has already been completed",
        );
      }

      const questionCount = await tx.studySessionQuestion.count({
        where: {
          sessionId: session.id,
        },
      });

      return {
        sessionId: session.id.toString(),
        status: "COMPLETED",
        completedAt,
        questionCount,
        answeredCount,
        correctCount,
        incorrectCount,
        skippedCount,
        unansweredCount: Math.max(
          0,
          questionCount - answeredCount - skippedCount,
        ),
      };
    });
  }
}
