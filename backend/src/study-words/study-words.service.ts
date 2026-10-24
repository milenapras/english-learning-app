
import {
    Injectable,
    NotFoundException,
  } from '@nestjs/common';
  import { PrismaService } from '../prisma/prisma.service';
  
  @Injectable()
  export class StudyWordsService {
    constructor(private readonly prisma: PrismaService) {}
  
    async findAll(userId: number, page = 1, limit = 20) {
      const where = {
        userId,
        removedAt: null,
      };
  
      const [items, total] = await this.prisma.$transaction([
        this.prisma.userStudyWord.findMany({
          where,
          include: {
            word: {
              include: {
                translations: {
                  orderBy: { isPreferred: 'desc' },
                },
              },
            },
          },
          orderBy: { addedAt: 'desc' },
          skip: (page - 1) * limit,
          take: limit,
        }),
        this.prisma.userStudyWord.count({ where }),
      ]);
  
      return {
        data: items,
        pagination: {
          page,
          limit,
          total,
          totalPages: Math.ceil(total / limit),
        },
      };
    }
  
    async add(userId: number, wordId: number) {
      const word = await this.prisma.word.findFirst({
        where: {
          id: wordId,
          source: 'CATALOG',
        },
        select: { id: true },
      });
  
      if (!word) {
        throw new NotFoundException('Word not found in catalog');
      }
  
      const existing = await this.prisma.userStudyWord.findUnique({
        where: {
          userId_wordId: { userId, wordId },
        },
      });
  
      if (existing) {
        if (existing.removedAt === null) {
          return existing;
        }
  
        return this.prisma.userStudyWord.update({
          where: { id: existing.id },
          data: { removedAt: null, addedAt: new Date() },
        });
      }
  
      return this.prisma.userStudyWord.create({
        data: { userId, wordId },
      });
    }
  
    async remove(userId: number, wordId: number) {
      const existing = await this.prisma.userStudyWord.findUnique({
        where: {
          userId_wordId: { userId, wordId },
        },
      });
  
      if (!existing || existing.removedAt !== null) {
        throw new NotFoundException('Word is not in your study list');
      }
  
      return this.prisma.userStudyWord.update({
        where: { id: existing.id },
        data: { removedAt: new Date() },
      });
    }
  }
  