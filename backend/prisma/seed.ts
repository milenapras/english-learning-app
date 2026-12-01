
import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../src/generated/prisma/client';

const adapter = new PrismaPg({
  connectionString: process.env.DATABASE_URL!,
});

const prisma = new PrismaClient({ adapter });

const words = [
  {
    english: 'apple',
    meanings: [
      {
        partOfSpeech: 'NOUN',
        cefrLevel: 'A1',
        definition: 'A round fruit with red, green, or yellow skin.',
        translations: ['яблоко'],
      },
    ],
  },
  {
    english: 'learn',
    meanings: [
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'A1',
        definition: 'To gain knowledge or skill through study or experience.',
        translations: ['учить', 'изучать'],
      },
    ],
  },
  {
    english: 'beautiful',
    meanings: [
      {
        partOfSpeech: 'ADJECTIVE',
        cefrLevel: 'A1',
        definition: 'Very attractive or pleasing to look at.',
        translations: ['красивый', 'прекрасный'],
      },
    ],
  },
  {
    english: 'journey',
    meanings: [
      {
        partOfSpeech: 'NOUN',
        cefrLevel: 'A2',
        definition: 'The act of travelling from one place to another.',
        translations: ['путешествие', 'поездка'],
      },
    ],
  },
  {
    english: 'improve',
    meanings: [
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'A2',
        definition: 'To become better or make something better.',
        translations: ['улучшать', 'совершенствовать'],
      },
    ],
  },
  {
    english: 'confident',
    meanings: [
      {
        partOfSpeech: 'ADJECTIVE',
        cefrLevel: 'B1',
        definition: 'Feeling sure about your abilities or yourself.',
        translations: ['уверенный'],
      },
    ],
  },
  {
    english: 'opportunity',
    meanings: [
      {
        partOfSpeech: 'NOUN',
        cefrLevel: 'B1',
        definition: 'A situation that makes it possible to do something.',
        translations: ['возможность', 'благоприятный случай'],
      },
    ],
  },
  {
    english: 'achieve',
    meanings: [
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'B1',
        definition: 'To succeed in doing or getting something.',
        translations: ['достигать', 'добиваться'],
      },
    ],
  },

  // Test word with three independent meanings
  {
    english: 'get',
    meanings: [
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'A2',
        definition: 'To receive or obtain something.',
        translations: ['получать', 'приобретать'],
      },
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'B1',
        definition: 'To understand something.',
        translations: ['понимать', 'улавливать'],
      },
      {
        partOfSpeech: 'VERB',
        cefrLevel: 'A2',
        definition: 'To arrive at a place.',
        translations: ['добираться', 'прибывать'],
      },
    ],
  },
] as const;

const systemCollections = [
  {
    name: 'Everyday English',
    description: 'Useful English words for everyday life.',
    words: [
      {
        english: 'apple',
        definition: 'A round fruit with red, green, or yellow skin.',
      },
      {
        english: 'beautiful',
        definition: 'Very attractive or pleasing to look at.',
      },
      {
        english: 'get',
        definition: 'To receive or obtain something.',
      },
    ],
  },
  {
    name: 'Travel & Journey',
    description: 'English vocabulary for travelling and exploring new places.',
    words: [
      {
        english: 'journey',
        definition: 'The act of travelling from one place to another.',
      },
      {
        english: 'get',
        definition: 'To arrive at a place.',
      },
      {
        english: 'opportunity',
        definition: 'A situation that makes it possible to do something.',
      },
    ],
  },
  {
    name: 'Learning & Success',
    description: 'Words about learning, personal growth and achievements.',
    words: [
      {
        english: 'learn',
        definition: 'To gain knowledge or skill through study or experience.',
      },
      {
        english: 'improve',
        definition: 'To become better or make something better.',
      },
      {
        english: 'confident',
        definition: 'Feeling sure about your abilities or yourself.',
      },
      {
        english: 'achieve',
        definition: 'To succeed in doing or getting something.',
      },
      {
        english: 'opportunity',
        definition: 'A situation that makes it possible to do something.',
      },
    ],
  },
] as const;

async function main() {
  let meaningsProcessed = 0;

  for (const item of words) {
    await prisma.$transaction(async (tx) => {
      let word = await tx.word.findFirst({
        where: {
          english: item.english,
          source: 'CATALOG',
          ownerId: null,
        },
      });

      if (!word) {
        word = await tx.word.create({
          data: {
            english: item.english,
            source: 'CATALOG',
            ownerId: null,
          },
        });
      }

      for (const meaningData of item.meanings) {
        const existingMeaning = await tx.wordMeaning.findFirst({
          where: {
            wordId: word.id,
            ownerId: null,
            partOfSpeech: meaningData.partOfSpeech,
            definition: meaningData.definition,
            deletedAt: null,
          },
        });

        const meaning = existingMeaning
          ? await tx.wordMeaning.update({
              where: { id: existingMeaning.id },
              data: {
                cefrLevel: meaningData.cefrLevel,
              },
            })
          : await tx.wordMeaning.create({
              data: {
                wordId: word.id,
                ownerId: null,
                partOfSpeech: meaningData.partOfSpeech,
                cefrLevel: meaningData.cefrLevel,
                definition: meaningData.definition,
              },
            });

        for (const [index, translationRu] of meaningData.translations.entries()) {
          await tx.wordTranslation.upsert({
            where: {
              meaningId_translationRu: {
                meaningId: meaning.id,
                translationRu,
              },
            },
            update: {
              isPreferred: index === 0,
            },
            create: {
              meaningId: meaning.id,
              translationRu,
              isPreferred: index === 0,
            },
          });
        }

        meaningsProcessed++;
      }
    });
  }

  let collectionsProcessed = 0;
  let collectionWordsProcessed = 0;

  for (const collectionData of systemCollections) {
    await prisma.$transaction(async (tx) => {
      let collection = await tx.wordCollection.findFirst({
        where: {
          ownerId: null,
          name: collectionData.name,
        },
      });

      if (!collection) {
        collection = await tx.wordCollection.create({
          data: {
            ownerId: null,
            name: collectionData.name,
            description: collectionData.description,
          },
        });
      } else {
        collection = await tx.wordCollection.update({
          where: { id: collection.id },
          data: {
            description: collectionData.description,
          },
        });
      }

      const existingLinks = await tx.collectionWord.findMany({
        where: {
          collectionId: collection.id,
        },
        select: {
          meaningId: true,
          sortOrder: true,
        },
      });

      const existingMeaningIds = new Set(
        existingLinks.map((link) => link.meaningId),
      );

      let nextSortOrder =
        existingLinks.length > 0
          ? Math.max(...existingLinks.map((link) => link.sortOrder)) + 1
          : 0;

      for (const item of collectionData.words) {
        const word = await tx.word.findFirst({
          where: {
            english: item.english,
            source: 'CATALOG',
            ownerId: null,
          },
        });

        if (!word) {
          throw new Error(
            `Catalog word "${item.english}" not found.`,
          );
        }

        const meaning = await tx.wordMeaning.findFirst({
          where: {
            wordId: word.id,
            ownerId: null,
            definition: item.definition,
            deletedAt: null,
          },
        });

        if (!meaning) {
          throw new Error(
            `Meaning "${item.definition}" for "${item.english}" not found.`,
          );
        }

        if (existingMeaningIds.has(meaning.id)) {
          continue;
        }

        await tx.collectionWord.create({
          data: {
            collectionId: collection.id,
            meaningId: meaning.id,
            sortOrder: nextSortOrder,
          },
        });

        existingMeaningIds.add(meaning.id);
        nextSortOrder++;
        collectionWordsProcessed++;
      }

      collectionsProcessed++;
    });
  }

  console.log(
    `Seed completed: ${words.length} words, ${meaningsProcessed} meanings, ${collectionsProcessed} system collections, ${collectionWordsProcessed} collection links processed.`,
  );
}

main()
  .catch((error) => {
    console.error('Seed failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
