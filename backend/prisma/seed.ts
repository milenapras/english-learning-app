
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
    partOfSpeech: 'NOUN',
    cefrLevel: 'A1',
    definition: 'A round fruit with red, green, or yellow skin.',
    translations: ['яблоко'],
  },
  {
    english: 'learn',
    partOfSpeech: 'VERB',
    cefrLevel: 'A1',
    definition: 'To gain knowledge or skill through study or experience.',
    translations: ['учить', 'изучать'],
  },
  {
    english: 'beautiful',
    partOfSpeech: 'ADJECTIVE',
    cefrLevel: 'A1',
    definition: 'Very attractive or pleasing to look at.',
    translations: ['красивый', 'прекрасный'],
  },
  {
    english: 'journey',
    partOfSpeech: 'NOUN',
    cefrLevel: 'A2',
    definition: 'The act of travelling from one place to another.',
    translations: ['путешествие', 'поездка'],
  },
  {
    english: 'improve',
    partOfSpeech: 'VERB',
    cefrLevel: 'A2',
    definition: 'To become better or make something better.',
    translations: ['улучшать', 'совершенствовать'],
  },
  {
    english: 'confident',
    partOfSpeech: 'ADJECTIVE',
    cefrLevel: 'B1',
    definition: 'Feeling sure about your abilities or yourself.',
    translations: ['уверенный'],
  },
  {
    english: 'opportunity',
    partOfSpeech: 'NOUN',
    cefrLevel: 'B1',
    definition: 'A situation that makes it possible to do something.',
    translations: ['возможность', 'благоприятный случай'],
  },
  {
    english: 'achieve',
    partOfSpeech: 'VERB',
    cefrLevel: 'B1',
    definition: 'To succeed in doing or getting something.',
    translations: ['достигать', 'добиваться'],
  },
] as const;

async function main() {
  for (const item of words) {
    await prisma.$transaction(async (tx) => {
      const existing = await tx.word.findFirst({
        where: {
          english: item.english,
          source: 'CATALOG',
          ownerId: null,
        },
      });

      const wordData = {
        partOfSpeech: item.partOfSpeech,
        cefrLevel: item.cefrLevel,
        definition: item.definition,
      };

      const word = existing
        ? await tx.word.update({
            where: { id: existing.id },
            data: wordData,
          })
        : await tx.word.create({
            data: {
              english: item.english,
              source: 'CATALOG',
              ...wordData,
            },
          });

      for (const [index, translationRu] of item.translations.entries()) {
        await tx.wordTranslation.upsert({
          where: {
            wordId_translationRu: {
              wordId: word.id,
              translationRu,
            },
          },
          update: {
            isPreferred: index === 0,
          },
          create: {
            translationRu,
            isPreferred: index === 0,
            wordId: word.id,
          },
        });
      }
    });
  }

  console.log(`Seed completed: ${words.length} words processed.`);
}

main()
  .catch((error) => {
    console.error('Seed failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
