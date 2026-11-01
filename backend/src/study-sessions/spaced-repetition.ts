export interface SpacedRepetitionResult {
  repetitions: number;
  intervalDays: number;
  consecutiveCorrect: number;
  nextReviewAt: Date;
  learnedAt: Date | null;
}

interface CalculateSpacedRepetitionParams {
  isCorrect: boolean;
  currentRepetitions: number;
  currentConsecutiveCorrect: number;
  currentLearnedAt: Date | null;
  now: Date;
}

export function calculateSpacedRepetition({
  isCorrect,
  currentRepetitions,
  currentConsecutiveCorrect,
  currentLearnedAt,
  now,
}: CalculateSpacedRepetitionParams): SpacedRepetitionResult {
  if (!isCorrect) {
    return {
      repetitions: 0,
      intervalDays: 0,
      consecutiveCorrect: 0,
      nextReviewAt: new Date(now.getTime() + 10 * 60 * 1000),
      learnedAt: null,
    };
  }

  const repetitions = currentRepetitions + 1;

  const intervals = [1, 3, 7, 14, 30];
  const intervalDays =
    intervals[Math.min(repetitions - 1, intervals.length - 1)];

  const learnedAt = repetitions >= 5 ? (currentLearnedAt ?? now) : null;

  return {
    repetitions,
    intervalDays,
    consecutiveCorrect: currentConsecutiveCorrect + 1,
    nextReviewAt: new Date(now.getTime() + intervalDays * 24 * 60 * 60 * 1000),
    learnedAt,
  };
}
