
import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class WordsService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll() {
    return this.prisma.word.findMany({
      where: {
        source: 'CATALOG',
      },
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
          orderBy: {
            isPreferred: 'desc',
          },
        },
      },
      orderBy: {
        english: 'asc',
      },
    });
  }
}
