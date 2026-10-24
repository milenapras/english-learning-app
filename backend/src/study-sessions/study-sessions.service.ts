
import {
    Injectable,
    BadRequestException,
    NotFoundException,
  } from '@nestjs/common';
  import { PrismaService } from '../prisma/prisma.service';
  import { CreateStudySessionDto } from './dto/create-study-session.dto';
  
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
      const selectedWords = await this.prisma.userStudyWord.findMany({
        where: {
          userId,
          removedAt: null,
          word: {
            source: 'CATALOG',
            translations: { some: {} },
          },
        },
        select: { wordId: true },
      });
  
      if (selectedWords.length === 0) {
        throw new BadRequestException(
          'Add words with translations to your study list before starting a lesson',
        );
      }
  
      const selectedWordIds = selectedWords.map((item) => item.wordId);
  
      const words = await this.prisma.word.findMany({
        where: {
          id: { in: selectedWordIds },
          source: 'CATALOG',
          translations: { some: {} },
        },
        include: {
          translations: {
            orderBy: { isPreferred: 'desc' },
          },
        },
      });
  
      const questionCount = Math.min(
        Math.max(dto.questionCount ?? 10, 1),
        20,
        words.length,
      );
  
      const questions = shuffle(words).slice(0, questionCount);
  
      // Варианты ответа могут использовать переводы из общего каталога.
      // Сами вопросы создаются только для слов, выбранных пользователем.
      const allTranslations =
        await this.prisma.wordTranslation.findMany({
          where: {
            word: { source: 'CATALOG' },
          },
          select: {
            id: true,
            wordId: true,
            translationRu: true,
          },
        });
  
      const session = await this.prisma.$transaction(async (tx) => {
        const createdSession = await tx.studySession.create({
          data: {
            userId,
            questionCount: questions.length,
            newWordCount: questions.length,
          },
        });
  
        for (const [index, word] of questions.entries()) {
          const correctTranslation = word.translations[0];
  
          // Не допускаем повторяющихся текстов вариантов.
          const seenTexts = new Set<string>([
            correctTranslation.translationRu,
          ]);
  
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
            orderBy: { sortOrder: 'asc' },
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
                orderBy: { sortOrder: 'asc' },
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
        throw new NotFoundException('Study session not found');
      }
  
      // BigInt не сериализуется в JSON напрямую — преобразуем ID в строки.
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
  }
  