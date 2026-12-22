
import { NotFoundException } from "@nestjs/common";
import { jest } from "@jest/globals";
import { StudyWordsService } from "./study-words.service";

describe("StudyWordsService", () => {
  let service: StudyWordsService;
  let prisma: any;

  beforeEach(() => {
    prisma = {
      $transaction: jest.fn(),
      userStudyWord: {
        findMany: jest.fn(),
        count: jest.fn(),
        findUnique: jest.fn(),
        create: jest.fn(),
        update: jest.fn(),
      },
      userWordProgress: {
        findMany: jest.fn(),
      },
      wordMeaning: {
        findFirst: jest.fn(),
      },
    };

    service = new StudyWordsService(prisma);
  });

  describe("findAll", () => {
    it("should return study words with pagination and progress", async () => {
      const items = [
        {
          id: 1n,
          userId: 10,
          meaningId: 5,
          addedAt: new Date(),
          removedAt: null,
          meaning: {
            id: 5,
            word: {
              id: 100n,
              english: "apple",
            },
            translations: [],
            examples: [],
          },
        },
      ];

      const progressItems = [
        {
          id: 2n,
          userId: 10,
          meaningId: 5,
          correctCount: 3,
          incorrectCount: 1,
          consecutiveCorrect: 2,
          repetitions: 2,
          intervalDays: 3,
          easeFactor: 2.5,
          lastReviewedAt: null,
          nextReviewAt: null,
          learnedAt: null,
          updatedAt: new Date(),
        },
      ];

      prisma.$transaction.mockResolvedValue([items, 1]);
      prisma.userWordProgress.findMany.mockResolvedValue(progressItems);

      const result = await service.findAll(10);

      expect(result.data).toHaveLength(1);
      expect(result.data[0].id).toBe("1");
      expect(result.data[0].meaning.word.id).toBe("100");
      expect(result.data[0].progress.id).toBe("2");
      expect(result.pagination).toEqual({
        page: 1,
        limit: 20,
        total: 1,
        totalPages: 1,
      });
    });

    it("should return null progress when no progress exists", async () => {
      const items = [
        {
          id: 1n,
          userId: 10,
          meaningId: 5,
          meaning: {
            id: 5,
            word: { id: 100n, english: "apple" },
            translations: [],
            examples: [],
          },
        },
      ];

      prisma.$transaction.mockResolvedValue([items, 1]);
      prisma.userWordProgress.findMany.mockResolvedValue([]);

      const result = await service.findAll(10);

      expect(result.data[0].progress).toBeNull();
    });

    it("should apply pagination and search filters", async () => {
      prisma.$transaction.mockResolvedValue([[], 0]);
      prisma.userWordProgress.findMany.mockResolvedValue([]);

      await service.findAll(10, 2, 5, "apple");

      const transactionQueries = prisma.$transaction.mock.calls[0][0];

      expect(transactionQueries).toHaveLength(2);

      expect(prisma.userStudyWord.findMany).toHaveBeenCalledWith(
        expect.objectContaining({
          skip: 5,
          take: 5,
          where: expect.objectContaining({
            userId: 10,
            removedAt: null,
            meaning: expect.objectContaining({
              deletedAt: null,
              isPublished: true,
              OR: expect.any(Array),
            }),
          }),
        }),
      );
    });
  });

  describe("findDue", () => {
    it("should return words that are due for review", async () => {
      const items = [
        {
          addedAt: new Date(),
          meaning: {
            id: 5,
            word: {
              id: 100n,
              english: "apple",
            },
            translations: [],
            userProgress: [
              {
                id: 2n,
                userId: 10,
                meaningId: 5,
                correctCount: 3,
                incorrectCount: 1,
                consecutiveCorrect: 2,
                repetitions: 2,
                intervalDays: 3,
                easeFactor: 2.5,
                lastReviewedAt: null,
                nextReviewAt: new Date(),
                learnedAt: null,
                updatedAt: new Date(),
              },
            ],
          },
        },
      ];

      prisma.userStudyWord.findMany.mockResolvedValue(items);

      const result = await service.findDue(10);

      expect(result.count).toBe(1);
      expect(result.data).toHaveLength(1);
      expect(result.data[0].meaning.word.id).toBe("100");
      expect(result.data[0].progress.id).toBe("2");
    });

    it("should return an empty list when there are no due words", async () => {
      prisma.userStudyWord.findMany.mockResolvedValue([]);

      const result = await service.findDue(10);

      expect(result).toEqual({
        count: 0,
        data: [],
      });
    });
  });

  describe("add", () => {
    it("should add a meaning from the catalog", async () => {
      prisma.wordMeaning.findFirst.mockResolvedValue({ id: 5 });
      prisma.userStudyWord.findUnique.mockResolvedValue(null);

      const created = {
        id: 1n,
        userId: 10,
        meaningId: 5,
        removedAt: null,
      };

      prisma.userStudyWord.create.mockResolvedValue(created);

      const result = await service.add(10, 5);

      expect(prisma.wordMeaning.findFirst).toHaveBeenCalledWith({
        where: {
          id: 5,
          ownerId: null,
          deletedAt: null,
          isPublished: true,
          word: {
            source: "CATALOG",
          },
        },
        select: { id: true },
      });

      expect(prisma.userStudyWord.create).toHaveBeenCalledWith({
        data: {
          userId: 10,
          meaningId: 5,
        },
      });

      expect(result).toEqual(created);
    });

    it("should return an existing active study word without creating a duplicate", async () => {
      const existing = {
        id: 1n,
        userId: 10,
        meaningId: 5,
        removedAt: null,
      };

      prisma.wordMeaning.findFirst.mockResolvedValue({ id: 5 });
      prisma.userStudyWord.findUnique.mockResolvedValue(existing);

      const result = await service.add(10, 5);

      expect(result).toEqual(existing);
      expect(prisma.userStudyWord.create).not.toHaveBeenCalled();
      expect(prisma.userStudyWord.update).not.toHaveBeenCalled();
    });

    it("should restore a previously removed study word", async () => {
      const existing = {
        id: 1n,
        userId: 10,
        meaningId: 5,
        removedAt: new Date(),
      };

      const restored = {
        ...existing,
        removedAt: null,
      };

      prisma.wordMeaning.findFirst.mockResolvedValue({ id: 5 });
      prisma.userStudyWord.findUnique.mockResolvedValue(existing);
      prisma.userStudyWord.update.mockResolvedValue(restored);

      const result = await service.add(10, 5);

      expect(prisma.userStudyWord.update).toHaveBeenCalledWith({
        where: { id: existing.id },
        data: {
          removedAt: null,
          addedAt: expect.any(Date),
        },
      });

      expect(result).toEqual(restored);
    });

    it("should throw NotFoundException when meaning is not available in catalog", async () => {
      prisma.wordMeaning.findFirst.mockResolvedValue(null);

      await expect(service.add(10, 999)).rejects.toThrow(
        NotFoundException,
      );

      expect(prisma.userStudyWord.findUnique).not.toHaveBeenCalled();
      expect(prisma.userStudyWord.create).not.toHaveBeenCalled();
    });
  });

  describe("remove", () => {
    it("should remove a meaning from the study list", async () => {
      const existing = {
        id: 1n,
        userId: 10,
        meaningId: 5,
        removedAt: null,
      };

      const removed = {
        ...existing,
        removedAt: new Date(),
      };

      prisma.userStudyWord.findUnique.mockResolvedValue(existing);
      prisma.userStudyWord.update.mockResolvedValue(removed);

      const result = await service.remove(10, 5);

      expect(prisma.userStudyWord.update).toHaveBeenCalledWith({
        where: { id: existing.id },
        data: {
          removedAt: expect.any(Date),
        },
      });

      expect(result).toEqual(removed);
    });

    it("should throw NotFoundException when meaning does not exist in study list", async () => {
      prisma.userStudyWord.findUnique.mockResolvedValue(null);

      await expect(service.remove(10, 5)).rejects.toThrow(
        NotFoundException,
      );

      expect(prisma.userStudyWord.update).not.toHaveBeenCalled();
    });

    it("should throw NotFoundException when meaning was already removed", async () => {
      prisma.userStudyWord.findUnique.mockResolvedValue({
        id: 1n,
        userId: 10,
        meaningId: 5,
        removedAt: new Date(),
      });

      await expect(service.remove(10, 5)).rejects.toThrow(
        NotFoundException,
      );

      expect(prisma.userStudyWord.update).not.toHaveBeenCalled();
    });
  });
});
