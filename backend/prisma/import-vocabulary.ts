
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../src/generated/prisma/client';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import 'dotenv/config';

const adapter = new PrismaPg({
  connectionString: process.env.DATABASE_URL!,
});

const prisma = new PrismaClient({ adapter });

const EXPECTED_OLD_MEANINGS = 88;
const EXPECTED_NEW_MEANINGS = 80;

async function main() {
  const batch = JSON.parse(
    readFileSync(
      resolve(process.cwd(), 'prisma/vocabulary/batch-001.json'),
      'utf-8',
    ),
  );

  const words = batch.words;
  const englishWords = words.map((word: any) => word.english);

  const newMeaningsCount = words.reduce(
    (sum: number, word: any) => sum + word.meanings.length,
    0,
  );

  if (words.length !== 50 || newMeaningsCount !== EXPECTED_NEW_MEANINGS) {
    throw new Error('Файл партии не прошёл проверку количества слов и значений.');
  }

  console.log('\n=== RESET AND REIMPORT PLAN ===');
  console.log(`Слов: ${words.length}`);
  console.log(`Новых значений: ${newMeaningsCount}`);

  await prisma.$transaction(
    async (tx) => {
      const existingWords = await tx.word.findMany({
        where: {
          english: { in: englishWords, mode: 'insensitive' },
          source: 'CATALOG',
          ownerId: null,
        },
        select: { id: true },
      });

      const wordIds = existingWords.map((word) => word.id);

      const oldMeanings = await tx.wordMeaning.findMany({
        where: {
          wordId: { in: wordIds },
          ownerId: null,
          isPublished: true,
          deletedAt: null,
        },
        select: { id: true },
      });

      const meaningIds = oldMeanings.map((meaning) => meaning.id);

      if (meaningIds.length !== EXPECTED_OLD_MEANINGS) {
        throw new Error(
          `Ожидалось ${EXPECTED_OLD_MEANINGS} старых значений, найдено ${meaningIds.length}. Сброс отменён.`,
        );
      }

      console.log(`Найдено старых значений: ${meaningIds.length}`);

      // Находим занятия, в которых эти значения были вопросами
      // или вариантами ответа.
      const affectedQuestions = await tx.studySessionQuestion.findMany({
        where: {
          OR: [
            { meaningId: { in: meaningIds } },
            { options: { some: { meaningId: { in: meaningIds } } } },
          ],
        },
        select: { id: true, sessionId: true },
      });

      const affectedSessionIds = [
        ...new Set(affectedQuestions.map((question) => question.sessionId)),
      ];

      if (affectedSessionIds.length > 0) {
        const allQuestions = await tx.studySessionQuestion.findMany({
          where: { sessionId: { in: affectedSessionIds } },
          select: { id: true },
        });

        const questionIds = allQuestions.map((question) => question.id);

        await tx.answerAttempt.deleteMany({
          where: { questionId: { in: questionIds } },
        });

        await tx.studySession.deleteMany({
          where: { id: { in: affectedSessionIds } },
        });
      }

      // Удаляем прогресс, личный список и связи с подборками.
      await tx.userWordProgress.deleteMany({
        where: { meaningId: { in: meaningIds } },
      });

      await tx.userStudyWord.deleteMany({
        where: { meaningId: { in: meaningIds } },
      });

      await tx.collectionWord.deleteMany({
        where: { meaningId: { in: meaningIds } },
      });

      // Удаляем старые значения.
      // Переводы, примеры и атрибуции значений удалятся каскадно.
      await tx.wordMeaning.deleteMany({
        where: { id: { in: meaningIds } },
      });

      // Удаляем только слова, у которых больше не осталось значений.
      // Слова с прежними скрытыми значениями Krumeto сохраняются.
      await tx.word.deleteMany({
        where: {
          id: { in: wordIds },
          meanings: { none: {} },
        },
      });

      // Повторно получаем оставшиеся слова.
      const remainingWords = await tx.word.findMany({
        where: {
          english: { in: englishWords, mode: 'insensitive' },
          source: 'CATALOG',
          ownerId: null,
        },
        select: { id: true, english: true },
      });

      const existingByEnglish = new Map(
        remainingWords.map((word) => [
          word.english.toLowerCase(),
          word.id,
        ]),
      );

      // Импортируем исправленную версию.
      for (const wordData of words) {
        const normalized = wordData.english.toLowerCase();

        let wordId = existingByEnglish.get(normalized);

        if (!wordId) {
          const createdWord = await tx.word.create({
            data: {
              english: wordData.english,
              entryType: wordData.entryType,
              source: 'CATALOG',
              ownerId: null,
            },
            select: { id: true },
          });

          wordId = createdWord.id;
          existingByEnglish.set(normalized, wordId);
        }

        for (const meaningData of wordData.meanings) {
          await tx.wordMeaning.create({
            data: {
              wordId,
              ownerId: null,
              partOfSpeech: meaningData.partOfSpeech,
              cefrLevel: meaningData.cefrLevel,
              pronunciation: meaningData.pronunciation,
              definition: meaningData.definition,
              isPublished: true,

              translations: {
                create: meaningData.translations.map(
                  (translationRu: string) => ({
                    translationRu,
                    isPreferred: false,
                  }),
                ),
              },

              examples: {
                create: meaningData.examples.map(
                  (example: any, index: number) => ({
                    sentenceEn: example.sentenceEn,
                    sentenceRu: example.sentenceRu,
                    sortOrder: index,
                  }),
                ),
              },
            },
          });
        }

        console.log(`Импортировано: ${wordData.english}`);
      }
    },
    { maxWait: 10000, timeout: 120000 },
  );

  console.log('\n=== RESET AND IMPORT COMPLETED ===');
  console.log(`Слов: ${words.length}`);
  console.log(`Значений: ${newMeaningsCount}`);
}

main()
  .catch((error) => {
    console.error('\nОшибка:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
