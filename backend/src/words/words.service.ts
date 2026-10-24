
import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { FindWordsQueryDto } from './dto/find-words-query.dto';

@Injectable()
export class WordsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(query: FindWordsQueryDto) {
    const { level, partOfSpeech } = query;
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;

    const where = {
      source: 'CATALOG' as const,
      ...(level && { cefrLevel: level }),
      ...(partOfSpeech && { partOfSpeech }),
    };

    const [words, total] = await this.prisma.$transaction([
      this.prisma.word.findMany({
        where,
        select: {
          id: true,
          english: true,
          partOfSpeech: true,
          cefrLevel: true,
          pronunciation: true,
          audioUrl: true,
          definition: true,
          translations: {
            select: {
              id: true,
              translationRu: true,
              isPreferred: true,
            },
            orderBy: { isPreferred: 'desc' },
          },
        },
        orderBy: { english: 'asc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.word.count({ where }),
    ]);

    return {
      data: words,
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
      },
    };
  }
}
