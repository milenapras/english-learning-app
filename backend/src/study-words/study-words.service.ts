import { Injectable, NotFoundException } from "@nestjs/common";
import { PrismaService } from "../prisma/prisma.service";

@Injectable()
export class StudyWordsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(userId: number, page = 1, limit = 20) {
    const where = {
      userId,
      removedAt: null,
    };

    const [items, total] = await this.prisma.$transaction([
      this.prisma.userStudyWord.findMany({
        where,
        include: {
          word: {
            include: {
              translations: {
                orderBy: { isPreferred: "desc" },
              },
            },
          },
        },
        orderBy: { addedAt: "desc" },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.userStudyWord.count({ where }),
    ]);

    const wordIds = items.map((item) => item.wordId);

    const progressItems = await this.prisma.userWordProgress.findMany({
      where: {
        userId,
        wordId: { in: wordIds },
      },
    });

    const progressMap = new Map(
      progressItems.map((item) => [item.wordId, item]),
    );

    return {
      data: items.map((item) => {
        const progress = progressMap.get(item.wordId);

        return {
          ...item,
          id: item.id.toString(),
          word: {
            ...item.word,
            id: item.word.id.toString(),
          },
          progress: progress
            ? {
                id: progress.id.toString(),
                userId: progress.userId,
                wordId: progress.wordId,
                correctCount: progress.correctCount,
                incorrectCount: progress.incorrectCount,
                consecutiveCorrect: progress.consecutiveCorrect,
                repetitions: progress.repetitions,
                intervalDays: progress.intervalDays,
                easeFactor: progress.easeFactor,
                lastReviewedAt: progress.lastReviewedAt,
                nextReviewAt: progress.nextReviewAt,
                learnedAt: progress.learnedAt,
                updatedAt: progress.updatedAt,
              }
            : null,
        };
      }),
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
      },
    };
  }

  async findDue(userId: number) {
    const now = new Date();

    const items = await this.prisma.userStudyWord.findMany({
      where: {
        userId,
        removedAt: null,
        word: {
          userProgress: {
            some: {
              userId,
              nextReviewAt: { lte: now },
            },
          },
        },
      },
      include: {
        word: {
          include: {
            translations: {
              orderBy: { isPreferred: "desc" },
            },
            userProgress: {
              where: {
                userId,
                nextReviewAt: { lte: now },
              },
            },
          },
        },
      },
      orderBy: { addedAt: "asc" },
    });

    const data = items.map((item) => {
      const { userProgress, ...word } = item.word;
      const progress = userProgress[0];

      return {
        word,
        progress: progress
          ? {
              id: progress.id.toString(),
              userId: progress.userId,
              wordId: progress.wordId,
              correctCount: progress.correctCount,
              incorrectCount: progress.incorrectCount,
              consecutiveCorrect: progress.consecutiveCorrect,
              repetitions: progress.repetitions,
              intervalDays: progress.intervalDays,
              easeFactor: progress.easeFactor,
              lastReviewedAt: progress.lastReviewedAt,
              nextReviewAt: progress.nextReviewAt,
              learnedAt: progress.learnedAt,
              updatedAt: progress.updatedAt,
            }
          : null,
      };
    });

    return {
      count: data.length,
      data,
    };
  }

  async add(userId: number, wordId: number) {
    const word = await this.prisma.word.findFirst({
      where: {
        id: wordId,
        source: "CATALOG",
      },
      select: { id: true },
    });

    if (!word) {
      throw new NotFoundException("Word not found in catalog");
    }

    const existing = await this.prisma.userStudyWord.findUnique({
      where: {
        userId_wordId: { userId, wordId },
      },
    });

    if (existing) {
      if (existing.removedAt === null) {
        return existing;
      }

      return this.prisma.userStudyWord.update({
        where: { id: existing.id },
        data: { removedAt: null, addedAt: new Date() },
      });
    }

    return this.prisma.userStudyWord.create({
      data: { userId, wordId },
    });
  }

  async remove(userId: number, wordId: number) {
    const existing = await this.prisma.userStudyWord.findUnique({
      where: {
        userId_wordId: { userId, wordId },
      },
    });

    if (!existing || existing.removedAt !== null) {
      throw new NotFoundException("Word is not in your study list");
    }

    return this.prisma.userStudyWord.update({
      where: { id: existing.id },
      data: { removedAt: new Date() },
    });
  }
}
