
-- 1. Create WordMeaning table
CREATE TABLE "WordMeaning" (
    "id" SERIAL NOT NULL,
    "wordId" INTEGER NOT NULL,
    "ownerId" INTEGER,
    "partOfSpeech" "PartOfSpeech" NOT NULL,
    "cefrLevel" "EnglishLevel",
    "pronunciation" TEXT,
    "audioUrl" TEXT,
    "definition" TEXT,
    "imageUrl" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "WordMeaning_pkey" PRIMARY KEY ("id")
);

-- 2. Create WordExample table
CREATE TABLE "WordExample" (
    "id" SERIAL NOT NULL,
    "meaningId" INTEGER NOT NULL,
    "sentenceEn" TEXT NOT NULL,
    "sentenceRu" TEXT,
    "sortOrder" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "WordExample_pkey" PRIMARY KEY ("id")
);

-- 3. Copy existing words into WordMeaning.
-- The new meaning ID is deliberately equal to the old Word ID.
INSERT INTO "WordMeaning" (
    "id",
    "wordId",
    "ownerId",
    "partOfSpeech",
    "cefrLevel",
    "pronunciation",
    "audioUrl",
    "definition",
    "createdAt",
    "updatedAt"
)
SELECT
    "id",
    "id",
    "ownerId",
    "partOfSpeech",
    "cefrLevel",
    "pronunciation",
    "audioUrl",
    "definition",
    "createdAt",
    "updatedAt"
FROM "Word";

-- Synchronize the new serial ID sequence.
SELECT setval(
    pg_get_serial_sequence('"WordMeaning"', 'id'),
    COALESCE((SELECT MAX("id") FROM "WordMeaning"), 1),
    EXISTS (SELECT 1 FROM "WordMeaning")
);

-- 4. Add nullable meaningId columns.
ALTER TABLE "WordTranslation"
    ADD COLUMN "meaningId" INTEGER;

ALTER TABLE "UserStudyWord"
    ADD COLUMN "meaningId" INTEGER;

ALTER TABLE "StudySessionQuestion"
    ADD COLUMN "meaningId" INTEGER;

ALTER TABLE "StudySessionOption"
    ADD COLUMN "meaningId" INTEGER;

ALTER TABLE "UserWordProgress"
    ADD COLUMN "meaningId" INTEGER;

ALTER TABLE "CollectionWord"
    ADD COLUMN "meaningId" INTEGER;

-- 5. Transfer existing relations.
-- Since WordMeaning.id = Word.id, the mapping is direct.
UPDATE "WordTranslation"
SET "meaningId" = "wordId";

UPDATE "UserStudyWord"
SET "meaningId" = "wordId";

UPDATE "StudySessionQuestion"
SET "meaningId" = "wordId";

UPDATE "StudySessionOption"
SET "meaningId" = "wordId";

UPDATE "UserWordProgress"
SET "meaningId" = "wordId";

UPDATE "CollectionWord"
SET "meaningId" = "wordId";

-- 6. Make meaningId required after transferring the data.
ALTER TABLE "WordTranslation"
    ALTER COLUMN "meaningId" SET NOT NULL;

ALTER TABLE "UserStudyWord"
    ALTER COLUMN "meaningId" SET NOT NULL;

ALTER TABLE "StudySessionQuestion"
    ALTER COLUMN "meaningId" SET NOT NULL;

ALTER TABLE "StudySessionOption"
    ALTER COLUMN "meaningId" SET NOT NULL;

ALTER TABLE "UserWordProgress"
    ALTER COLUMN "meaningId" SET NOT NULL;

ALTER TABLE "CollectionWord"
    ALTER COLUMN "meaningId" SET NOT NULL;

-- 7. Remove old foreign keys.
ALTER TABLE "WordTranslation"
    DROP CONSTRAINT "WordTranslation_wordId_fkey";

ALTER TABLE "UserStudyWord"
    DROP CONSTRAINT "UserStudyWord_wordId_fkey";

ALTER TABLE "StudySessionQuestion"
    DROP CONSTRAINT "StudySessionQuestion_wordId_fkey";

ALTER TABLE "StudySessionOption"
    DROP CONSTRAINT "StudySessionOption_wordId_fkey";

ALTER TABLE "UserWordProgress"
    DROP CONSTRAINT "UserWordProgress_wordId_fkey";

ALTER TABLE "CollectionWord"
    DROP CONSTRAINT "CollectionWord_wordId_fkey";

-- 8. Remove old indexes and unique indexes.
DROP INDEX "WordTranslation_wordId_idx";
DROP INDEX "WordTranslation_wordId_translationRu_key";

DROP INDEX "UserStudyWord_wordId_idx";
DROP INDEX "UserStudyWord_userId_wordId_key";

DROP INDEX "StudySessionQuestion_wordId_idx";
DROP INDEX "StudySessionQuestion_sessionId_wordId_key";

DROP INDEX "UserWordProgress_userId_wordId_key";

DROP INDEX "CollectionWord_wordId_idx";

-- 9. Change CollectionWord primary key.
ALTER TABLE "CollectionWord"
    DROP CONSTRAINT "CollectionWord_pkey";

ALTER TABLE "CollectionWord"
    ADD CONSTRAINT "CollectionWord_pkey"
    PRIMARY KEY ("collectionId", "meaningId");

-- 10. Remove old wordId columns.
ALTER TABLE "WordTranslation"
    DROP COLUMN "wordId";

ALTER TABLE "UserStudyWord"
    DROP COLUMN "wordId";

ALTER TABLE "StudySessionQuestion"
    DROP COLUMN "wordId";

ALTER TABLE "StudySessionOption"
    DROP COLUMN "wordId";

ALTER TABLE "UserWordProgress"
    DROP COLUMN "wordId";

ALTER TABLE "CollectionWord"
    DROP COLUMN "wordId";

-- 11. Remove fields that now belong to WordMeaning.
DROP INDEX "Word_cefrLevel_idx";

ALTER TABLE "Word"
    DROP COLUMN "partOfSpeech",
    DROP COLUMN "cefrLevel",
    DROP COLUMN "pronunciation",
    DROP COLUMN "audioUrl",
    DROP COLUMN "definition";

-- 12. Create new indexes.
CREATE INDEX "WordMeaning_wordId_ownerId_idx"
    ON "WordMeaning"("wordId", "ownerId");

CREATE INDEX "WordMeaning_ownerId_idx"
    ON "WordMeaning"("ownerId");

CREATE INDEX "WordMeaning_cefrLevel_idx"
    ON "WordMeaning"("cefrLevel");

CREATE INDEX "WordExample_meaningId_sortOrder_idx"
    ON "WordExample"("meaningId", "sortOrder");

CREATE INDEX "WordTranslation_meaningId_idx"
    ON "WordTranslation"("meaningId");

CREATE UNIQUE INDEX "WordTranslation_meaningId_translationRu_key"
    ON "WordTranslation"("meaningId", "translationRu");

CREATE INDEX "UserStudyWord_meaningId_idx"
    ON "UserStudyWord"("meaningId");

CREATE UNIQUE INDEX "UserStudyWord_userId_meaningId_key"
    ON "UserStudyWord"("userId", "meaningId");

CREATE INDEX "StudySessionQuestion_meaningId_idx"
    ON "StudySessionQuestion"("meaningId");

CREATE UNIQUE INDEX "StudySessionQuestion_sessionId_meaningId_key"
    ON "StudySessionQuestion"("sessionId", "meaningId");

CREATE INDEX "StudySessionOption_meaningId_idx"
    ON "StudySessionOption"("meaningId");

CREATE UNIQUE INDEX "UserWordProgress_userId_meaningId_key"
    ON "UserWordProgress"("userId", "meaningId");

CREATE INDEX "CollectionWord_meaningId_idx"
    ON "CollectionWord"("meaningId");

-- 13. Create new foreign keys.
ALTER TABLE "WordMeaning"
    ADD CONSTRAINT "WordMeaning_wordId_fkey"
    FOREIGN KEY ("wordId") REFERENCES "Word"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "WordMeaning"
    ADD CONSTRAINT "WordMeaning_ownerId_fkey"
    FOREIGN KEY ("ownerId") REFERENCES "User"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "WordExample"
    ADD CONSTRAINT "WordExample_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "WordTranslation"
    ADD CONSTRAINT "WordTranslation_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "UserStudyWord"
    ADD CONSTRAINT "UserStudyWord_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "StudySessionQuestion"
    ADD CONSTRAINT "StudySessionQuestion_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "StudySessionOption"
    ADD CONSTRAINT "StudySessionOption_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "UserWordProgress"
    ADD CONSTRAINT "UserWordProgress_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "CollectionWord"
    ADD CONSTRAINT "CollectionWord_meaningId_fkey"
    FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;
