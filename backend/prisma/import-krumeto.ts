
import 'dotenv/config';

import { existsSync, readFileSync, writeFileSync, renameSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../src/generated/prisma/client';

const SQLITE_PATH =
  `${process.env.HOME}/Downloads/krumeto-data-2026-10-25.sqlite`;

const CHECKPOINT_PATH =
  `${process.env.HOME}/english-learning-krumeto-checkpoint.json`;

const BATCH_SIZE = 100;

const adapter = new PrismaPg({
  connectionString: process.env.DATABASE_URL!,
});

const prisma = new PrismaClient({ adapter });

const posMap: Record<string, string> = {
  noun: 'NOUN',
  verb: 'VERB',
  adj: 'ADJECTIVE',
  adv: 'ADVERB',
  pron: 'PRONOUN',
  prep: 'PREPOSITION',
  conj: 'CONJUNCTION',
  det: 'DETERMINER',
  intj: 'INTERJECTION',
  phrase: 'PHRASE',
};

function mapPos(pos: string): string {
  return posMap[pos] ?? 'OTHER';
}

function mapCefr(value: string | null): string | null {
  const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  return value && levels.includes(value) ? value : null;
}

function readCheckpoint(): number {
  if (!existsSync(CHECKPOINT_PATH)) {
    return 0;
  }

  const data = JSON.parse(readFileSync(CHECKPOINT_PATH, 'utf8'));
  return Number.isInteger(data.lastEntryId) ? data.lastEntryId : 0;
}

function saveCheckpoint(lastEntryId: number): void {
  const temporaryPath = `${CHECKPOINT_PATH}.tmp`;

  writeFileSync(
    temporaryPath,
    JSON.stringify({ lastEntryId }, null, 2),
    'utf8',
  );

  renameSync(temporaryPath, CHECKPOINT_PATH);
}

async function main() {
  if (!process.env.DATABASE_URL) {
    throw new Error('DATABASE_URL is not set.');
  }

  if (!existsSync(SQLITE_PATH)) {
    throw new Error(`SQLite database not found: ${SQLITE_PATH}`);
  }

  const db = new DatabaseSync(SQLITE_PATH, { readOnly: true });

  try {
    const source = await prisma.dictionarySource.upsert({
      where: { name: 'krumeto' },
      update: {
        websiteUrl: 'https://krumeto.com/data',
        licenseName: 'CC BY-SA 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
        attributionText:
          'Krumeto English dictionary data, October 25, 2026. See the Krumeto source registry for component-level source and license information.',
        version: '2026-10-25',
      },
      create: {
        name: 'krumeto',
        websiteUrl: 'https://krumeto.com/data',
        licenseName: 'CC BY-SA 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
        attributionText:
          'Krumeto English dictionary data, October 25, 2026. See the Krumeto source registry for component-level source and license information.',
        version: '2026-10-25',
      },
    });

    const getEntries = db.prepare(`
      SELECT e.id, e.lemma, e.pos, e.cefr
      FROM entries e
      WHERE e.id > ?
        AND EXISTS (
          SELECT 1
          FROM senses s
          WHERE s.entry_id = e.id
        )
      ORDER BY e.id
      LIMIT ?
    `);

    const getSenses = db.prepare(`
      SELECT id, gloss
      FROM senses
      WHERE entry_id = ?
      ORDER BY ord, id
    `);

    const getTranslations = db.prepare(`
      SELECT
        MIN(id) AS id,
        TRIM(text) AS text
      FROM translations
      WHERE sense_id = ?
        AND lang = 'ru'
        AND TRIM(text) <> ''
      GROUP BY LOWER(TRIM(text))
      ORDER BY MIN(id)
    `);

    const getExamples = db.prepare(`
      SELECT rowid AS id, text, source
      FROM sense_examples
      WHERE sense_id = ?
        AND TRIM(text) <> ''
      ORDER BY rowid
    `);

    const lastEntryId = readCheckpoint();

    const entries = getEntries.all(
      lastEntryId,
      BATCH_SIZE,
    ) as {
      id: number;
      lemma: string;
      pos: string;
      cefr: string | null;
    }[];

    if (entries.length === 0) {
      console.log('No more entries to import.');
      console.log(`Last processed entry ID: ${lastEntryId}`);
      return;
    }

    const entryIds = entries.map((entry) => String(entry.id));

    const existingAttributions =
      await prisma.wordSourceAttribution.findMany({
        where: {
          sourceId: source.id,
          externalId: { in: entryIds },
        },
        select: { externalId: true },
      });

    const existingIds = new Set(
      existingAttributions
        .map((item) => item.externalId)
        .filter((id): id is string => id !== null),
    );

    let imported = 0;
    let skipped = 0;
    let lastProcessedId = lastEntryId;

    console.log(
      `Starting batch: ${entries.length} entries, after ID ${lastEntryId}`,
    );

    for (const entry of entries) {
      const externalId = String(entry.id);

      if (!entry.lemma?.trim()) {
        skipped++;
        lastProcessedId = entry.id;
        saveCheckpoint(lastProcessedId);
        continue;
      }

      if (existingIds.has(externalId)) {
        skipped++;
        lastProcessedId = entry.id;
        saveCheckpoint(lastProcessedId);
        continue;
      }

      const senses = getSenses.all(entry.id) as {
        id: number;
        gloss: string;
      }[];

      const meanings = [];

      for (const sense of senses) {
        const translations = getTranslations.all(sense.id) as {
          id: number;
          text: string;
        }[];

        const examples = getExamples.all(sense.id) as {
          id: number;
          text: string;
          source: string;
        }[];

        meanings.push({
          partOfSpeech: mapPos(entry.pos) as never,
          cefrLevel: mapCefr(entry.cefr) as never,
          definition: sense.gloss,

          sources: {
            create: {
              sourceId: source.id,
              externalId: String(sense.id),
              attributionText: 'Imported from the Krumeto dataset.',
            },
          },

          translations: {
            create: translations.map((translation) => ({
              translationRu: translation.text.trim(),

              sources: {
                create: {
                  sourceId: source.id,
                  externalId: String(translation.id),
                  attributionText: 'Imported from the Krumeto dataset.',
                },
              },
            })),
          },

          examples: {
            create: examples.map((example, index) => ({
              sentenceEn: example.text.trim(),
              sortOrder: index,

              sources: {
                create: {
                  sourceId: source.id,
                  externalId: String(example.id),
                  attributionText:
                    `Imported from Krumeto; original source: ${example.source}.`,
                },
              },
            })),
          },
        });
      }

      await prisma.word.create({
        data: {
          english: entry.lemma.trim(),
          entryType: 'WORD',
          source: 'CATALOG',

          meanings: {
            create: meanings,
          },

          sources: {
            create: {
              sourceId: source.id,
              externalId,
              attributionText: 'Imported from the Krumeto dataset.',
            },
          },
        },
      });

      imported++;
      lastProcessedId = entry.id;
      saveCheckpoint(lastProcessedId);

      if (imported % 50 === 0) {
        console.log(
          `Imported in this batch: ${imported}; skipped: ${skipped}; last ID: ${lastProcessedId}`,
        );
      }
    }

    console.log('\nBatch finished.');
    console.log(`Imported: ${imported}`);
    console.log(`Skipped: ${skipped}`);
    console.log(`Last processed ID: ${lastProcessedId}`);
    console.log(`Checkpoint: ${CHECKPOINT_PATH}`);
  } finally {
    db.close();
  }
}

main()
  .catch((error) => {
    console.error('Import failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
