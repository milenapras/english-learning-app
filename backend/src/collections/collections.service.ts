
import {
    ForbiddenException,
    Injectable,
    NotFoundException,
  } from '@nestjs/common';
  import { PrismaService } from '../prisma/prisma.service';
  import { CreateCollectionDto } from './dto/create-collection.dto';
  import { UpdateCollectionDto } from './dto/update-collection.dto';
  
  @Injectable()
  export class CollectionsService {
    constructor(private readonly prisma: PrismaService) {}
  
    // Системные подборки и личные подборки пользователя
    async findAll(userId: number) {
        const collections = await this.prisma.wordCollection.findMany({
          where: {
            OR: [{ ownerId: null }, { ownerId: userId }],
          },
          include: {
            _count: {
              select: {
                words: {
                  where: {
                    meaning: {
                      deletedAt: null,
                      OR: [
                        {
                          ownerId: null,
                          isPublished: true,
                          word: { source: 'CATALOG', ownerId: null },
                        },
                        {
                          ownerId: userId,
                        },
                      ],
                    },
                  },
                },
              },
            },
          },
          orderBy: [{ ownerId: 'desc' }, { createdAt: 'desc' }],
        });
      
        return collections.map((collection) => ({
          ...collection,
          type: collection.ownerId === null ? 'SYSTEM' : 'USER',
          wordsCount: collection._count.words,
          _count: undefined,
        }));
      }
  
    // Просмотр подборки и её содержимого
    async findOne(userId: number, collectionId: number) {
      const collection = await this.prisma.wordCollection.findFirst({
        where: {
          id: collectionId,
          OR: [{ ownerId: null }, { ownerId: userId }],
        },
        include: {
          words: {
            where: {
                meaning: {
                  deletedAt: null,
                  OR: [
                    {
                      ownerId: null,
                      isPublished: true,
                      word: { source: 'CATALOG', ownerId: null },
                    },
                    {
                      ownerId: userId,
                    },
                  ],
                },
              },
            include: {
              meaning: {
                include: {
                  word: true,
                  translations: {
                    orderBy: { isPreferred: 'desc' },
                  },
                  examples: {
                    orderBy: { sortOrder: 'asc' },
                  },
                },
              },
            },
            orderBy: { sortOrder: 'asc' },
          },
        },
      });
  
      if (!collection) {
        throw new NotFoundException('Collection not found');
      }
  
      return {
        ...collection,
        type: collection.ownerId === null ? 'SYSTEM' : 'USER',
      };
    }
  
    // Создание личной подборки
    async create(userId: number, dto: CreateCollectionDto) {
      return this.prisma.wordCollection.create({
        data: {
          ownerId: userId,
          name: dto.name.trim(),
          description: dto.description?.trim() || null,
          imageUrl: dto.imageUrl?.trim() || null,
        },
      });
    }
  
    // Проверка, что подборка принадлежит пользователю
    private async findOwnedCollection(userId: number, collectionId: number) {
      const collection = await this.prisma.wordCollection.findUnique({
        where: { id: collectionId },
      });
  
      if (!collection) {
        throw new NotFoundException('Collection not found');
      }
  
      if (collection.ownerId === null) {
        throw new ForbiddenException('System collections cannot be modified');
      }
  
      if (collection.ownerId !== userId) {
        throw new NotFoundException('Collection not found');
      }
  
      return collection;
    }
  
    // Редактирование личной подборки
    async update(
        userId: number,
        collectionId: number,
        dto: UpdateCollectionDto,
      ) {
        await this.findOwnedCollection(userId, collectionId);

        return this.prisma.wordCollection.update({
          where: { id: collectionId },
          data: {
            ...(dto.name !== undefined && {
              name: dto.name.trim(),
            }),
            ...(dto.description !== undefined && {
              description: dto.description?.trim() || null,
            }),
            ...(dto.imageUrl !== undefined && {
              imageUrl: dto.imageUrl?.trim() || null,
            }),
          },
        });
    }
  
    // Удаление личной подборки
    async remove(userId: number, collectionId: number) {
      await this.findOwnedCollection(userId, collectionId);
  
      await this.prisma.wordCollection.delete({
        where: { id: collectionId },
      });
  
      return { message: 'Collection deleted successfully' };
    }
  
    // Проверка, можно ли добавить значение слова в подборку
    private async findEligibleMeaning(
      userId: number,
      meaningId: number,
      isSystem: boolean,
    ) {
      const meaning = await this.prisma.wordMeaning.findFirst({
        where: {
          id: meaningId,
          deletedAt: null,
          OR: isSystem
            ? [
                {
                    ownerId: null,
                    isPublished: true,
                    word: { source: 'CATALOG', ownerId: null },
                },
                ]
            : [
                {
                    ownerId: null,
                    isPublished: true,
                    word: { source: 'CATALOG', ownerId: null },
                },
                {
                    ownerId: userId,
                },
                ],
        },
        select: { id: true },
      });
  
      if (!meaning) {
        throw new NotFoundException('Meaning not found or unavailable');
      }
  
      return meaning;
    }
  
    // Добавление значения слова в подборку
    async addWord(
      userId: number,
      collectionId: number,
      meaningId: number,
    ) {
      const collection = await this.prisma.wordCollection.findUnique({
        where: { id: collectionId },
      });
  
      if (!collection) {
        throw new NotFoundException('Collection not found');
      }
  
      await this.findOwnedCollection(userId, collectionId);
  
      await this.findEligibleMeaning(userId, meaningId, false);
  
      const existing = await this.prisma.collectionWord.findUnique({
        where: {
          collectionId_meaningId: { collectionId, meaningId },
        },
      });
  
      if (existing) {
        return existing;
      }
  
      const lastItem = await this.prisma.collectionWord.aggregate({
        where: { collectionId },
        _max: { sortOrder: true },
      });
  
      return this.prisma.collectionWord.create({
        data: {
          collectionId,
          meaningId,
          sortOrder: (lastItem._max.sortOrder ?? -1) + 1,
        },
      });
    }
  
    // Удаление значения слова из подборки
    async removeWord(
      userId: number,
      collectionId: number,
      meaningId: number,
    ) {
      await this.findOwnedCollection(userId, collectionId);
  
      const result = await this.prisma.collectionWord.deleteMany({
        where: { collectionId, meaningId },
      });
  
      if (result.count === 0) {
        throw new NotFoundException('Word not found in collection');
      }
  
      return { message: 'Word removed from collection' };
    }
  
    // Добавление всех слов подборки в личный список
    async addAllToStudyList(userId: number, collectionId: number) {
      const collection = await this.prisma.wordCollection.findFirst({
        where: {
          id: collectionId,
          OR: [{ ownerId: null }, { ownerId: userId }],
        },
        include: {
          words: {
            where: {
              meaning: { deletedAt: null },
            },
            include: {
              meaning: {
                select: {
                  id: true,
                  ownerId: true,
                  isPublished: true,
                  word: {
                    select: {
                      source: true,
                      ownerId: true,
                    },
                  },
                },
              },
            },
          },
        },
      });
  
      if (!collection) {
        throw new NotFoundException('Collection not found');
      }
  
      const eligibleMeanings = collection.words.filter(({ meaning }) => {
        const isPublishedCatalogMeaning =
          meaning.ownerId === null &&
          meaning.isPublished &&
          meaning.word.source === 'CATALOG' &&
          meaning.word.ownerId === null;
      
        if (collection.ownerId === null) {
          return isPublishedCatalogMeaning;
        }
      
        return isPublishedCatalogMeaning || meaning.ownerId === userId;
      });
  
      let added = 0;
      let reactivated = 0;
  
      await this.prisma.$transaction(async (tx) => {
        for (const item of eligibleMeanings) {
          const existing = await tx.userStudyWord.findUnique({
            where: {
              userId_meaningId: {
                userId,
                meaningId: item.meaning.id,
              },
            },
          });
  
          if (!existing) {
            await tx.userStudyWord.create({
              data: {
                userId,
                meaningId: item.meaning.id,
              },
            });
            added++;
          } else if (existing.removedAt !== null) {
            await tx.userStudyWord.update({
              where: { id: existing.id },
              data: {
                removedAt: null,
                addedAt: new Date(),
              },
            });
            reactivated++;
          }
        }
      });
  
      return {
        message: 'Collection words added to study list',
        total: eligibleMeanings.length,
        added,
        reactivated,
        alreadyActive: eligibleMeanings.length - added - reactivated,
      };
    }
  }
  