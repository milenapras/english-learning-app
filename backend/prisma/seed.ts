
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
    description: 'Essential English vocabulary for everyday communication and daily life.',
    words: [
      'already',
      'although',
      'available',
      'avoid',
      'be',
      'because',
      'change',
      'come',
      'different',
      'do',
      'enough',
      'get',
      'give',
      'go',
      'have',
      'important',
      'know',
      'make',
      'need',
      'people',
      'place',
      'possible',
      'still',
      'sure',
      'take',
      'thing',
      'think',
      'time',
      'use',
      'usually',
      'want',
      'way',
      'without',
      'work',
    ],
  },
  {
    name: 'Travel & Journey',
    description: 'Useful vocabulary for travelling, transportation and exploring new places.',
    words: [
      'already',
      'between',
      'come',
      'during',
      'early',
      'enough',
      'experience',
      'get',
      'go',
      'know',
      'opportunity',
      'people',
      'place',
      'possible',
      'reason',
      'result',
      'still',
      'take',
      'time',
      'way',
      'without',
    ],
  },
  {
    name: 'Learning & Success',
    description: 'Vocabulary for education, personal development, work and achieving goals.',
    words: [
      'although',
      'available',
      'avoid',
      'change',
      'decision',
      'different',
      'enough',
      'experience',
      'explain',
      'forget',
      'important',
      'improve',
      'learn',
      'manage',
      'need',
      'opportunity',
      'possible',
      'ready',
      'reason',
      'remember',
      'result',
      'suggest',
      'think',
      'want',
      'work',
    ],
  },
] as const;


async function main() {
  let meaningsProcessed = 0;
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

      
    for (const english of collectionData.words) {
      const word = await tx.word.findFirst({
        where: {
          english,
          source: 'CATALOG',
          ownerId: null,
        },
      });

      if (!word) {
        throw new Error(`Catalog word "${english}" not found.`);
      }

      const meanings = await tx.wordMeaning.findMany({
        where: {
          wordId: word.id,
          ownerId: null,
          isPublished: true,
          deletedAt: null,
          translations: {
            some: {},
          },
        },
        select: {
          id: true,
        },
        orderBy: {
          id: 'asc',
        },
      });

      if (meanings.length === 0) {
        throw new Error(
          `No published meanings with translations found for "${english}".`,
        );
      }

      for (const meaning of meanings) {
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
