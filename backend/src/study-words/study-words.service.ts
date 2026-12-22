
import { Injectable, NotFoundException } from "@nestjs/common";

import { PrismaService } from "../prisma/prisma.service";

@Injectable()
export class StudyWordsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(
    userId: number,
    page = 1,
    limit = 20,
    search?: string,
  ) {
    
    const where = {
      userId,
      removedAt: null,
      meaning: {
        deletedAt: null,
        isPublished: true,
        ...(search && {
          OR: [
            {
              word: {
                english: {
                  contains: search,
                  mode: 'insensitive' as const,
                },
              },
            },
            {
              translations: {
                some: {
                  translationRu: {
                    contains: search,
                    mode: 'insensitive' as const,
                  },
                },
              },
            },
          ],
        }),
      },
    };


    const [items, total] = await this.prisma.$transaction([
      this.prisma.userStudyWord.findMany({
        where,
        include: {
          meaning: {
            include: {
              word: true,
              translations: {
                orderBy: { isPreferred: "desc" },
              },
              examples: true,
            },
          },
        },
        orderBy: { addedAt: "desc" },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.userStudyWord.count({ where }),
    ]);

    const meaningIds = items.map((item) => item.meaningId);

    const progressItems = await this.prisma.userWordProgress.findMany({
      where: {
        userId,
        meaningId: { in: meaningIds },
      },
    });

    const progressMap = new Map(
      progressItems.map((item) => [item.meaningId, item]),
    );

    return {
      data: items.map((item) => {
        const progress = progressMap.get(item.meaningId);

        return {
          ...item,
          id: item.id.toString(),
          meaning: {
            ...item.meaning,
            word: {
              ...item.meaning.word,
              id: item.meaning.word.id.toString(),
            },
          },
          progress: progress
            ? {
                id: progress.id.toString(),
                userId: progress.userId,
                meaningId: progress.meaningId,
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
      include: {
        meaning: {
          include: {
            word: true,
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
      const { userProgress, ...meaning } = item.meaning;
      const progress = userProgress[0];

      return {
        meaning: {
          ...meaning,
          word: {
            ...meaning.word,
            id: meaning.word.id.toString(),
          },
        },
        progress: progress
          ? {
              id: progress.id.toString(),
              userId: progress.userId,
              meaningId: progress.meaningId,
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

  async add(userId: number, meaningId: number) {
    const meaning = await this.prisma.wordMeaning.findFirst({
      where: {
        id: meaningId,
        ownerId: null,
        deletedAt: null,
        isPublished: true,
        word: {
          source: "CATALOG",
        },
      },
      select: { id: true },
    });

    if (!meaning) {
      throw new NotFoundException("Meaning not found in catalog");
    }

    const existing = await this.prisma.userStudyWord.findUnique({
      where: {
        userId_meaningId: { userId, meaningId },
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
      data: { userId, meaningId },
    });
  }

  async remove(userId: number, meaningId: number) {
    const existing = await this.prisma.userStudyWord.findUnique({
      where: {
        userId_meaningId: { userId, meaningId },
      },
    });

    if (!existing || existing.removedAt !== null) {
      throw new NotFoundException("Meaning is not in your study list");
    }

    return this.prisma.userStudyWord.update({
      where: { id: existing.id },
      data: { removedAt: new Date() },
    });
  }
}
