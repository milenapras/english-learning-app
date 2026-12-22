-- CreateEnum
CREATE TYPE "WordEntryType" AS ENUM ('WORD', 'PHRASAL_VERB', 'IDIOM', 'FIXED_EXPRESSION');

-- CreateEnum
CREATE TYPE "UsageLabelType" AS ENUM ('DOMAIN', 'REGISTER', 'REGION', 'FREQUENCY');

-- CreateEnum
CREATE TYPE "WordFormType" AS ENUM ('SPELLING_VARIANT', 'INFLECTION');

-- CreateEnum
CREATE TYPE "EnglishVariant" AS ENUM ('GENERAL', 'US', 'UK', 'AU');

-- AlterTable
ALTER TABLE "Word" ADD COLUMN     "entryType" "WordEntryType" NOT NULL DEFAULT 'WORD';

-- CreateTable
CREATE TABLE "UsageLabel" (
    "id" SERIAL NOT NULL,
    "code" TEXT NOT NULL,
    "nameRu" TEXT NOT NULL,
    "type" "UsageLabelType" NOT NULL,

    CONSTRAINT "UsageLabel_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "MeaningUsageLabel" (
    "meaningId" INTEGER NOT NULL,
    "labelId" INTEGER NOT NULL,

    CONSTRAINT "MeaningUsageLabel_pkey" PRIMARY KEY ("meaningId","labelId")
);

-- CreateTable
CREATE TABLE "WordForm" (
    "id" SERIAL NOT NULL,
    "wordId" INTEGER NOT NULL,
    "form" TEXT NOT NULL,
    "type" "WordFormType" NOT NULL,
    "variant" "EnglishVariant" NOT NULL DEFAULT 'GENERAL',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "WordForm_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "DictionarySource" (
    "id" SERIAL NOT NULL,
    "name" TEXT NOT NULL,
    "websiteUrl" TEXT,
    "licenseName" TEXT,
    "licenseUrl" TEXT,
    "attributionText" TEXT,
    "version" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "DictionarySource_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "WordSourceAttribution" (
    "id" SERIAL NOT NULL,
    "wordId" INTEGER NOT NULL,
    "sourceId" INTEGER NOT NULL,
    "externalId" TEXT,
    "sourceUrl" TEXT,
    "licenseName" TEXT,
    "attributionText" TEXT,

    CONSTRAINT "WordSourceAttribution_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "MeaningSourceAttribution" (
    "id" SERIAL NOT NULL,
    "meaningId" INTEGER NOT NULL,
    "sourceId" INTEGER NOT NULL,
    "externalId" TEXT,
    "sourceUrl" TEXT,
    "licenseName" TEXT,
    "attributionText" TEXT,

    CONSTRAINT "MeaningSourceAttribution_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "TranslationSourceAttribution" (
    "id" SERIAL NOT NULL,
    "translationId" INTEGER NOT NULL,
    "sourceId" INTEGER NOT NULL,
    "externalId" TEXT,
    "sourceUrl" TEXT,
    "licenseName" TEXT,
    "attributionText" TEXT,

    CONSTRAINT "TranslationSourceAttribution_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ExampleSourceAttribution" (
    "id" SERIAL NOT NULL,
    "exampleId" INTEGER NOT NULL,
    "sourceId" INTEGER NOT NULL,
    "externalId" TEXT,
    "sourceUrl" TEXT,
    "licenseName" TEXT,
    "attributionText" TEXT,

    CONSTRAINT "ExampleSourceAttribution_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "UsageLabel_code_key" ON "UsageLabel"("code");

-- CreateIndex
CREATE INDEX "UsageLabel_type_idx" ON "UsageLabel"("type");

-- CreateIndex
CREATE INDEX "MeaningUsageLabel_labelId_idx" ON "MeaningUsageLabel"("labelId");

-- CreateIndex
CREATE INDEX "WordForm_form_idx" ON "WordForm"("form");

-- CreateIndex
CREATE INDEX "WordForm_variant_idx" ON "WordForm"("variant");

-- CreateIndex
CREATE UNIQUE INDEX "WordForm_wordId_form_type_variant_key" ON "WordForm"("wordId", "form", "type", "variant");

-- CreateIndex
CREATE UNIQUE INDEX "DictionarySource_name_key" ON "DictionarySource"("name");

-- CreateIndex
CREATE INDEX "WordSourceAttribution_wordId_idx" ON "WordSourceAttribution"("wordId");

-- CreateIndex
CREATE INDEX "WordSourceAttribution_sourceId_idx" ON "WordSourceAttribution"("sourceId");

-- CreateIndex
CREATE INDEX "WordSourceAttribution_sourceId_externalId_idx" ON "WordSourceAttribution"("sourceId", "externalId");

-- CreateIndex
CREATE INDEX "MeaningSourceAttribution_meaningId_idx" ON "MeaningSourceAttribution"("meaningId");

-- CreateIndex
CREATE INDEX "MeaningSourceAttribution_sourceId_idx" ON "MeaningSourceAttribution"("sourceId");

-- CreateIndex
CREATE INDEX "MeaningSourceAttribution_sourceId_externalId_idx" ON "MeaningSourceAttribution"("sourceId", "externalId");

-- CreateIndex
CREATE INDEX "TranslationSourceAttribution_translationId_idx" ON "TranslationSourceAttribution"("translationId");

-- CreateIndex
CREATE INDEX "TranslationSourceAttribution_sourceId_idx" ON "TranslationSourceAttribution"("sourceId");

-- CreateIndex
CREATE INDEX "TranslationSourceAttribution_sourceId_externalId_idx" ON "TranslationSourceAttribution"("sourceId", "externalId");

-- CreateIndex
CREATE INDEX "ExampleSourceAttribution_exampleId_idx" ON "ExampleSourceAttribution"("exampleId");

-- CreateIndex
CREATE INDEX "ExampleSourceAttribution_sourceId_idx" ON "ExampleSourceAttribution"("sourceId");

-- CreateIndex
CREATE INDEX "ExampleSourceAttribution_sourceId_externalId_idx" ON "ExampleSourceAttribution"("sourceId", "externalId");

-- CreateIndex
CREATE INDEX "Word_entryType_idx" ON "Word"("entryType");

-- AddForeignKey
ALTER TABLE "MeaningUsageLabel" ADD CONSTRAINT "MeaningUsageLabel_meaningId_fkey" FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "MeaningUsageLabel" ADD CONSTRAINT "MeaningUsageLabel_labelId_fkey" FOREIGN KEY ("labelId") REFERENCES "UsageLabel"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "WordForm" ADD CONSTRAINT "WordForm_wordId_fkey" FOREIGN KEY ("wordId") REFERENCES "Word"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "WordSourceAttribution" ADD CONSTRAINT "WordSourceAttribution_wordId_fkey" FOREIGN KEY ("wordId") REFERENCES "Word"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "WordSourceAttribution" ADD CONSTRAINT "WordSourceAttribution_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES "DictionarySource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "MeaningSourceAttribution" ADD CONSTRAINT "MeaningSourceAttribution_meaningId_fkey" FOREIGN KEY ("meaningId") REFERENCES "WordMeaning"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "MeaningSourceAttribution" ADD CONSTRAINT "MeaningSourceAttribution_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES "DictionarySource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "TranslationSourceAttribution" ADD CONSTRAINT "TranslationSourceAttribution_translationId_fkey" FOREIGN KEY ("translationId") REFERENCES "WordTranslation"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "TranslationSourceAttribution" ADD CONSTRAINT "TranslationSourceAttribution_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES "DictionarySource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ExampleSourceAttribution" ADD CONSTRAINT "ExampleSourceAttribution_exampleId_fkey" FOREIGN KEY ("exampleId") REFERENCES "WordExample"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ExampleSourceAttribution" ADD CONSTRAINT "ExampleSourceAttribution_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES "DictionarySource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
