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
  wordId: number;
  translationRu: string;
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

    // 1. Получаем активные слова пользователя.
    const selectedWords = await this.prisma.userStudyWord.findMany({
      where: {
        userId,
        removedAt: null,
        word: {
          source: "CATALOG",
          translations: { some: {} },
        },
      },
      select: { wordId: true },
    });

    if (selectedWords.length === 0) {
      throw new BadRequestException(
        "Add words with translations to your study list before starting a lesson",
      );
    }

    const selectedWordIds = selectedWords.map((item) => item.wordId);

    // 2. Получаем слова вместе с переводами и прогрессом.
    const words = await this.prisma.word.findMany({
      where: {
        id: { in: selectedWordIds },
        source: "CATALOG",
        translations: { some: {} },
      },
      include: {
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

    // 3. Определяем количество вопросов.
    const questionCount = Math.min(
      Math.max(dto.questionCount ?? 10, 1),
      20,
      words.length,
    );

    // 4. Разделяем слова на ожидающие повторения и остальные.
    const dueWords = words.filter((word) =>
      word.userProgress.some(
        (progress) =>
          progress.nextReviewAt !== null && progress.nextReviewAt <= now,
      ),
    );

    const otherWords = words.filter(
      (word) => !dueWords.some((dueWord) => dueWord.id === word.id),
    );

    // 5. Сначала выбираем слова для повторения.
    // Если их недостаточно, добавляем остальные случайные слова.
    const questions = [...shuffle(dueWords), ...shuffle(otherWords)].slice(
      0,
      questionCount,
    );

    // 6. Считаем действительно новые слова.
    const newWordCount = questions.filter(
      (word) => word.userProgress.length === 0,
    ).length;

    // 7. Получаем варианты переводов для неправильных ответов.
    const allTranslations = await this.prisma.wordTranslation.findMany({
      where: {
        word: { source: "CATALOG" },
      },
      select: {
        id: true,
        wordId: true,
        translationRu: true,
      },
    });

    // 8. Создаём урок и вопросы в одной транзакции.
    const session = await this.prisma.$transaction(async (tx) => {
      const createdSession = await tx.studySession.create({
        data: {
          userId,
          questionCount: questions.length,
          newWordCount,
        },
      });

      for (const [index, word] of questions.entries()) {
        const correctTranslation = word.translations[0];

        const seenTexts = new Set<string>([correctTranslation.translationRu]);

        const distractors: TranslationCandidate[] = [];

        for (const candidate of shuffle(allTranslations)) {
          if (candidate.wordId === word.id) continue;
          if (seenTexts.has(candidate.translationRu)) continue;

          seenTexts.add(candidate.translationRu);
          distractors.push(candidate);

          if (distractors.length === 3) break;
        }

        const options = shuffle([
          {
            wordId: word.id,
            translationId: correctTranslation.id,
            translationTextSnapshot: correctTranslation.translationRu,
          },
          ...distractors.map((item) => ({
            wordId: item.wordId,
            translationId: item.id,
            translationTextSnapshot: item.translationRu,
          })),
        ]);

        await tx.studySessionQuestion.create({
          data: {
            sessionId: createdSession.id,
            wordId: word.id,
            sortOrder: index + 1,
            options: {
              create: options.map((option, optionIndex) => ({
                ...option,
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

      const answeredCount = attempts.length;
      const correctCount = attempts.filter(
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
        unansweredCount: Math.max(0, session.questionCount - answeredCount),
        accuracy:
          answeredCount > 0
            ? Math.round((correctCount / answeredCount) * 100)
            : 0,
      };
    });
  }

  async getStats(userId: number) {
    const [
      totalSessions,
      completedSessions,
      inProgressSessions,
      answeredCount,
      correctCount,
      studyWordsCount,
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
        where: { userId },
      }),

      this.prisma.answerAttempt.count({
        where: {
          userId,
          isCorrect: true,
        },
      }),

      this.prisma.userStudyWord.count({
        where: {
          userId,
          removedAt: null,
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
    };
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
            wordId: true,
            sortOrder: true,
            word: {
              select: {
                english: true,
                partOfSpeech: true,
                cefrLevel: true,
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
      questions: session.questions.map((question) => ({
        ...question,
        id: question.id.toString(),
        options: question.options.map((option) => ({
          ...option,
          id: option.id.toString(),
        })),
      })),
    };
  }

  async submitAnswer(userId: number, sessionId: bigint, dto: SubmitAnswerDto) {
    const questionId = BigInt(dto.questionId);
    const selectedOptionId = BigInt(dto.selectedOptionId);

    return this.prisma.$transaction(async (tx) => {
      // 1. Проверяем, что урок принадлежит текущему пользователю.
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

      // 2. Проверяем, что вопрос входит именно в этот урок.
      const question = await tx.studySessionQuestion.findFirst({
        where: {
          id: questionId,
          sessionId: session.id,
        },
        include: {
          options: {
            select: {
              id: true,
              wordId: true,
              translationTextSnapshot: true,
            },
          },
        },
      });

      if (!question) {
        throw new NotFoundException("Question not found in this study session");
      }

      // 3. Запрещаем повторно отвечать на тот же вопрос.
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
        throw new ConflictException("You have already answered this question");
      }

      // 4. Убеждаемся, что вариант принадлежит этому вопросу.
      const selectedOption = question.options.find(
        (option) => option.id === selectedOptionId,
      );

      if (!selectedOption) {
        throw new BadRequestException(
          "Selected option does not belong to this question",
        );
      }

      // 5. Сервер самостоятельно определяет правильность ответа.
      const isCorrect = selectedOption.wordId === question.wordId;

      const now = new Date();

      // 6. Получаем текущий прогресс слова.
      const currentProgress = await tx.userWordProgress.findUnique({
        where: {
          userId_wordId: {
            userId,
            wordId: question.wordId,
          },
        },
      });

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
        currentConsecutiveCorrect: currentProgress?.consecutiveCorrect ?? 0,
        currentLearnedAt: currentProgress?.learnedAt ?? null,
        now,
      });

      // 7. Сохраняем ответ и обновляем прогресс атомарно.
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
          userId_wordId: {
            userId,
            wordId: question.wordId,
          },
        },
        create: {
          userId,
          wordId: question.wordId,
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

      // 8. Находим правильный вариант для показа результата.
      const correctOption = question.options.find(
        (option) => option.wordId === question.wordId,
      );

      return {
        questionId: question.id.toString(),
        isCorrect,
        selectedOption: {
          id: selectedOption.id.toString(),
          translationTextSnapshot: selectedOption.translationTextSnapshot,
        },
        correctOption: correctOption
          ? {
              id: correctOption.id.toString(),
              translationTextSnapshot: correctOption.translationTextSnapshot,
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
        throw new ConflictException("Study session has already been completed");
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
        },
      });

      const correctCount = attempts.filter(
        (attempt) => attempt.isCorrect,
      ).length;

      const incorrectCount = attempts.length - correctCount;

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

      return {
        sessionId: session.id.toString(),
        status: "COMPLETED",
        completedAt,
        questionCount: await tx.studySessionQuestion.count({
          where: {
            sessionId: session.id,
          },
        }),
        answeredCount: attempts.length,
        correctCount,
        incorrectCount,
        unansweredCount: Math.max(
          0,
          (await tx.studySessionQuestion.count({
            where: {
              sessionId: session.id,
            },
          })) - attempts.length,
        ),
      };
    });
  }
}
