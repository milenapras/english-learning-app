import { calculateSpacedRepetition } from "./spaced-repetition";

describe("calculateSpacedRepetition", () => {
  const now = new Date("2026-11-01T12:00:00.000Z");

  it.each([
    [0, 1, 1],
    [1, 2, 3],
    [2, 3, 7],
    [3, 4, 14],
    [4, 5, 30],
    [5, 6, 30],
  ])(
    "should set interval to %i repetitions correctly",
    (currentRepetitions, expectedRepetitions, expectedInterval) => {
      const result = calculateSpacedRepetition({
        isCorrect: true,
        currentRepetitions,
        currentConsecutiveCorrect: currentRepetitions,
        currentLearnedAt: null,
        now,
      });

      expect(result.repetitions).toBe(expectedRepetitions);
      expect(result.intervalDays).toBe(expectedInterval);
      expect(result.nextReviewAt.getTime()).toBe(
        now.getTime() + expectedInterval * 24 * 60 * 60 * 1000,
      );
    },
  );

  it("should mark a word as learned after the fifth correct repetition", () => {
    const result = calculateSpacedRepetition({
      isCorrect: true,
      currentRepetitions: 4,
      currentConsecutiveCorrect: 4,
      currentLearnedAt: null,
      now,
    });

    expect(result.repetitions).toBe(5);
    expect(result.intervalDays).toBe(30);
    expect(result.learnedAt).toEqual(now);
  });

  it("should preserve the original learnedAt after learning", () => {
    const originalLearnedAt = new Date("2026-10-01T12:00:00.000Z");

    const result = calculateSpacedRepetition({
      isCorrect: true,
      currentRepetitions: 5,
      currentConsecutiveCorrect: 5,
      currentLearnedAt: originalLearnedAt,
      now,
    });

    expect(result.learnedAt).toEqual(originalLearnedAt);
    expect(result.intervalDays).toBe(30);
  });

  it("should reset progress after an incorrect answer", () => {
    const result = calculateSpacedRepetition({
      isCorrect: false,
      currentRepetitions: 5,
      currentConsecutiveCorrect: 5,
      currentLearnedAt: now,
      now,
    });

    expect(result.repetitions).toBe(0);
    expect(result.intervalDays).toBe(0);
    expect(result.consecutiveCorrect).toBe(0);
    expect(result.learnedAt).toBeNull();
    expect(result.nextReviewAt.getTime()).toBe(now.getTime() + 10 * 60 * 1000);
  });
});
