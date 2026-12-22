
import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { FindWordsQueryDto } from './dto/find-words-query.dto';
import { CreateWordDto } from './dto/create-word.dto';
import { CreateMeaningDto } from './dto/create-meaning.dto';
import { UpdateMeaningDto } from './dto/update-meaning.dto';

@Injectable()
export class WordsService {
  constructor(private readonly prisma: PrismaService) {}

  
  async findAll(query: FindWordsQueryDto) {
    const { level, partOfSpeech, search } = query;

    const page = query.page ?? 1;
    const limit = query.limit ?? 20;

    const where = {
      ownerId: null,
      deletedAt: null,
      isPublished: true,
      translations: {
        some: {},
      },
      word: {
        source: 'CATALOG' as const,
      },
      ...(level && { cefrLevel: level }),
      ...(partOfSpeech && { partOfSpeech }),
      ...(search && {
        OR: [
          {
            word: {
              english: {
                contains: search,
                mode: 'insensitive' as const,
              },
            },
          },
          {
            translations: {
              some: {
                translationRu: {
                  contains: search,
                  mode: 'insensitive' as const,
                },
              },
            },
          },
        ],
      }),
    };


    const [meanings, total] = await Promise.all([
      this.prisma.wordMeaning.findMany({
        where,
        select: {
          id: true,
          wordId: true,
          partOfSpeech: true,
          cefrLevel: true,
          pronunciation: true,
          audioUrl: true,
          definition: true,
          imageUrl: true,

          word: {
            select: {
              english: true,
            },
          },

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

          examples: {
            select: {
              id: true,
              sentenceEn: true,
              sentenceRu: true,
              sortOrder: true,
            },
            orderBy: {
              sortOrder: 'asc',
            },
          },
        },

        orderBy: {
          word: {
            english: 'asc',
          },
        },

        skip: (page - 1) * limit,
        take: limit,
      }),

      this.prisma.wordMeaning.count({ where }),
    ]);

    return {
      data: meanings,
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
      },
    };
  }


  async create(userId: number, dto: CreateWordDto) {
    return this.prisma.word.create({
      data: {
        english: dto.english.trim(),
        source: 'USER',
        ownerId: userId,

        meanings: {
          create: {
            ownerId: userId,
            partOfSpeech: dto.partOfSpeech,

            ...(dto.cefrLevel && {
              cefrLevel: dto.cefrLevel,
            }),

            ...(dto.pronunciation && {
              pronunciation: dto.pronunciation,
            }),

            ...(dto.definition && {
              definition: dto.definition,
            }),

            ...(dto.audioUrl && {
              audioUrl: dto.audioUrl,
            }),

            ...(dto.imageUrl && {
              imageUrl: dto.imageUrl,
            }),

            translations: {
              create: dto.translations.map((translation, index) => ({
                translationRu: translation.trim(),
                isPreferred: index === 0,
              })),
            },

            examples: {
              create: (dto.examples ?? []).map((example, index) => ({
                sentenceEn: example.sentenceEn,
                sentenceRu: example.sentenceRu,
                sortOrder: index,
              })),
            },
          },
        },
      },

      include: {
        meanings: {
          include: {
            translations: true,
            examples: true,
          },
        },
      },
    });
  }
  async addMeaning(userId: number, wordId: number, dto: CreateMeaningDto) {
    const word = await this.prisma.word.findUnique({
      where: { id: wordId },
      select: {
        id: true,
        source: true,
        ownerId: true,
      },
    });

    if (!word) {
      throw new NotFoundException('Word not found');
    }

    // Нельзя добавлять значения к чужому личному слову
    if (word.source === 'USER' && word.ownerId !== userId) {
      throw new ForbiddenException('You cannot add a meaning to this word');
    }

    return this.prisma.wordMeaning.create({
      data: {
        wordId,
        ownerId: userId,
        partOfSpeech: dto.partOfSpeech,

        ...(dto.cefrLevel && { cefrLevel: dto.cefrLevel }),
        ...(dto.pronunciation && { pronunciation: dto.pronunciation }),
        ...(dto.definition && { definition: dto.definition }),
        ...(dto.audioUrl && { audioUrl: dto.audioUrl }),
        ...(dto.imageUrl && { imageUrl: dto.imageUrl }),

        translations: {
          create: dto.translations.map((translation, index) => ({
            translationRu: translation.trim(),
            isPreferred: index === 0,
          })),
        },

        examples: {
          create: (dto.examples ?? []).map((example, index) => ({
            sentenceEn: example.sentenceEn,
            sentenceRu: example.sentenceRu,
            sortOrder: index,
          })),
        },
      },
      include: {
        word: {
          select: {
            id: true,
            english: true,
          },
        },
        translations: true,
        examples: true,
      },
    });
  }
  async findMyWords(userId: number) {
    return this.prisma.wordMeaning.findMany({
      where: {
        ownerId: userId,
        deletedAt: null,
      },
      include: {
        word: {
          select: {
            id: true,
            english: true,
            source: true,
          },
        },
        translations: {
          orderBy: {
            isPreferred: 'desc',
          },
        },
        examples: {
          orderBy: {
            sortOrder: 'asc',
          },
        },
      },
      orderBy: {
        createdAt: 'desc',
      },
    });
  }

  async updateMeaning(
    userId: number,
    meaningId: number,
    dto: UpdateMeaningDto,
  ) {
    const meaning = await this.prisma.wordMeaning.findUnique({
      where: { id: meaningId },
      select: {
        id: true,
        ownerId: true,
        deletedAt: true,
      },
    });

    if (!meaning) {
      throw new NotFoundException('Meaning not found');
    }

    if (meaning.ownerId !== userId) {
      throw new ForbiddenException(
        'You cannot edit this meaning',
      );
    }

    if (meaning.deletedAt !== null) {
      throw new NotFoundException('Meaning not found');
    }

    return this.prisma.$transaction(async (tx) => {
      if (dto.translations !== undefined) {
        await tx.wordTranslation.deleteMany({
          where: { meaningId },
        });

        await tx.wordTranslation.createMany({
          data: dto.translations.map((translation, index) => ({
            meaningId,
            translationRu: translation.trim(),
            isPreferred: index === 0,
          })),
        });
      }

      if (dto.examples !== undefined) {
        await tx.wordExample.deleteMany({
          where: { meaningId },
        });

        if (dto.examples.length > 0) {
          await tx.wordExample.createMany({
            data: dto.examples.map((example, index) => ({
              meaningId,
              sentenceEn: example.sentenceEn,
              sentenceRu: example.sentenceRu,
              sortOrder: index,
            })),
          });
        }
      }

      return tx.wordMeaning.update({
        where: { id: meaningId },
        data: {
          ...(dto.partOfSpeech !== undefined && {
            partOfSpeech: dto.partOfSpeech,
          }),
          ...(dto.cefrLevel !== undefined && {
            cefrLevel: dto.cefrLevel,
          }),
          ...(dto.pronunciation !== undefined && {
            pronunciation: dto.pronunciation,
          }),
          ...(dto.definition !== undefined && {
            definition: dto.definition,
          }),
          ...(dto.audioUrl !== undefined && {
            audioUrl: dto.audioUrl,
          }),
          ...(dto.imageUrl !== undefined && {
            imageUrl: dto.imageUrl,
          }),
        },
        include: {
          word: {
            select: {
              id: true,
              english: true,
              source: true,
            },
          },
          translations: true,
          examples: {
            orderBy: {
              sortOrder: 'asc',
            },
          },
        },
      });
    });
  }

  async deleteMeaning(userId: number, meaningId: number) {
    const meaning = await this.prisma.wordMeaning.findUnique({
      where: { id: meaningId },
      select: {
        id: true,
        ownerId: true,
        deletedAt: true,
      },
    });

    if (!meaning) {
      throw new NotFoundException('Meaning not found');
    }

    if (meaning.ownerId !== userId) {
      throw new ForbiddenException('You cannot delete this meaning');
    }

    if (meaning.deletedAt !== null) {
      throw new NotFoundException('Meaning not found');
    }

    await this.prisma.wordMeaning.update({
      where: { id: meaningId },
      data: {
        deletedAt: new Date(),
      },
    });

    return {
      message: 'Meaning deleted successfully',
    };
  }

}
