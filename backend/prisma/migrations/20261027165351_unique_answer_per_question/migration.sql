/*
  Warnings:

  - A unique constraint covering the columns `[userId,questionId]` on the table `AnswerAttempt` will be added. If there are existing duplicate values, this will fail.

*/
-- CreateIndex
CREATE UNIQUE INDEX "AnswerAttempt_userId_questionId_key" ON "AnswerAttempt"("userId", "questionId");
