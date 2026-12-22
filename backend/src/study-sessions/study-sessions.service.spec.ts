
import {
    BadRequestException,
    ConflictException,
    NotFoundException,
  } from "@nestjs/common";
  import { jest } from "@jest/globals";
  import { StudySessionsService } from "./study-sessions.service";

  describe("StudySessionsService", () => {
    let service: StudySessionsService;
    let prisma: any;
    let tx: any;

    const userId = 10;
    const sessionId = 100n;
    const questionId = 200n;
    const correctOptionId = 300n;
    const incorrectOptionId = 301n;

    const dto = {
      questionId: questionId.toString(),
      selectedOptionId: correctOptionId.toString(),
      responseTimeMs: 1500,
    };

    beforeEach(() => {
      tx = {
        studySession: {
          findFirst: jest.fn(),
        },
        studySessionQuestion: {
          findFirst: jest.fn(),
        },
        answerAttempt: {
          findFirst: jest.fn(),
          create: jest.fn(),
        },
        userWordProgress: {
          findUnique: jest.fn(),
          upsert: jest.fn(),
        },
      };

      prisma = {
        $transaction: jest.fn(async (callback: any) => callback(tx)),
      };

      service = new StudySessionsService(prisma);
    });

    function mockValidQuestion() {
      return {
        id: questionId,
        sessionId,
        meaningId: 50,
        options: [
          {
            id: correctOptionId,
            meaningId: 50,
            translationTextSnapshot: "яблоко",
          },
          {
            id: incorrectOptionId,
            meaningId: 60,
            translationTextSnapshot: "груша",
          },
        ],
      };
    }

    function mockValidSession() {
      tx.studySession.findFirst.mockResolvedValue({
        id: sessionId,
        status: "IN_PROGRESS",
      });

      tx.studySessionQuestion.findFirst.mockResolvedValue(
        mockValidQuestion(),
      );

      tx.answerAttempt.findFirst.mockResolvedValue(null);
      tx.userWordProgress.findUnique.mockResolvedValue(null);
    }

    describe("submitAnswer", () => {
      it("should save a correct answer and update progress", async () => {
        mockValidSession();

        tx.answerAttempt.create.mockResolvedValue({});
        tx.userWordProgress.upsert.mockResolvedValue({
          correctCount: 1,
          incorrectCount: 0,
          consecutiveCorrect: 1,
          repetitions: 1,
          intervalDays: 1,
          nextReviewAt: new Date(),
        });

        const result = await service.submitAnswer(
          userId,
          sessionId,
          dto,
        );

        expect(tx.answerAttempt.create).toHaveBeenCalledWith({
          data: {
            userId,
            questionId,
            selectedOptionId: correctOptionId,
            isCorrect: true,
            responseTimeMs: 1500,
          },
        });

        expect(tx.userWordProgress.upsert).toHaveBeenCalled();

        expect(result.isCorrect).toBe(true);
        expect(result.selectedOption.translationTextSnapshot).toBe(
          "яблоко",
        );
        expect(result.correctOption.translationTextSnapshot).toBe(
          "яблоко",
        );
        expect(result.progress.correctCount).toBe(1);
      });

      it("should save an incorrect answer", async () => {
        mockValidSession();

        tx.answerAttempt.create.mockResolvedValue({});
        tx.userWordProgress.upsert.mockResolvedValue({
          correctCount: 0,
          incorrectCount: 1,
          consecutiveCorrect: 0,
          repetitions: 0,
          intervalDays: 0,
          nextReviewAt: new Date(),
        });

        const result = await service.submitAnswer(userId, sessionId, {
          ...dto,
          selectedOptionId: incorrectOptionId.toString(),
        });

        expect(result.isCorrect).toBe(false);
        expect(result.selectedOption.translationTextSnapshot).toBe(
          "груша",
        );
        expect(result.correctOption.translationTextSnapshot).toBe(
          "яблоко",
        );

        expect(tx.userWordProgress.upsert).toHaveBeenCalledWith(
          expect.objectContaining({
            create: expect.objectContaining({
              correctCount: 0,
              incorrectCount: 1,
            }),
          }),
        );
      });

      it("should throw NotFoundException when session does not exist", async () => {
        tx.studySession.findFirst.mockResolvedValue(null);

        await expect(
          service.submitAnswer(userId, sessionId, dto),
        ).rejects.toThrow(NotFoundException);

        expect(tx.studySessionQuestion.findFirst).not.toHaveBeenCalled();
      });

      it("should throw ConflictException when session is completed", async () => {
        tx.studySession.findFirst.mockResolvedValue({
          id: sessionId,
          status: "COMPLETED",
        });

        await expect(
          service.submitAnswer(userId, sessionId, dto),
        ).rejects.toThrow(ConflictException);

        expect(tx.studySessionQuestion.findFirst).not.toHaveBeenCalled();
      });

      it("should throw NotFoundException when question does not belong to session", async () => {
        tx.studySession.findFirst.mockResolvedValue({
          id: sessionId,
          status: "IN_PROGRESS",
        });

        tx.studySessionQuestion.findFirst.mockResolvedValue(null);

        await expect(
          service.submitAnswer(userId, sessionId, dto),
        ).rejects.toThrow(NotFoundException);

        expect(tx.answerAttempt.create).not.toHaveBeenCalled();
      });

      it("should throw ConflictException when question was already answered", async () => {
        mockValidSession();

        tx.answerAttempt.findFirst.mockResolvedValue({
          id: 500n,
        });

        await expect(
          service.submitAnswer(userId, sessionId, dto),
        ).rejects.toThrow(ConflictException);

        expect(tx.answerAttempt.create).not.toHaveBeenCalled();
      });

      it("should throw BadRequestException when option does not belong to question", async () => {
        mockValidSession();

        await expect(
          service.submitAnswer(userId, sessionId, {
            ...dto,
            selectedOptionId: "999",
          }),
        ).rejects.toThrow(BadRequestException);

        expect(tx.answerAttempt.create).not.toHaveBeenCalled();
      });

      it("should skip the question when its review date has not arrived", async () => {
        mockValidSession();

        tx.userWordProgress.findUnique.mockResolvedValue({
          easeFactor: 2.5,
          nextReviewAt: new Date(Date.now() + 60_000),
        });

        tx.answerAttempt.create.mockResolvedValue({});

        const result = await service.submitAnswer(
          userId,
          sessionId,
          dto,
        );

        expect(result).toEqual({
          questionId: questionId.toString(),
          isSkipped: true,
          isCorrect: null,
          selectedOption: null,
          correctOption: null,
          progress: null,
        });

        expect(tx.answerAttempt.create).toHaveBeenCalledWith({
          data: {
            userId,
            questionId,
            selectedOptionId: null,
            isCorrect: false,
            responseTimeMs: 1500,
          },
        });

        expect(tx.userWordProgress.upsert).not.toHaveBeenCalled();
      });

      it("should not save progress if saving the answer fails", async () => {
        mockValidSession();

        tx.answerAttempt.create.mockRejectedValue(
          new Error("Database error"),
        );

        await expect(
          service.submitAnswer(userId, sessionId, dto),
        ).rejects.toThrow("Database error");

        expect(tx.userWordProgress.upsert).not.toHaveBeenCalled();
      });
    });
  });
