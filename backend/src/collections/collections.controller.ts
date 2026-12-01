
import {
    Controller,
    Get,
    Post,
    Patch,
    Delete,
    Body,
    Param,
    ParseIntPipe,
    UseGuards,
    Req,
  } from '@nestjs/common';
  
  import { AuthGuard } from '@nestjs/passport';
  import { Request } from 'express';
  
  import { CollectionsService } from './collections.service';
  import { CreateCollectionDto } from './dto/create-collection.dto';
  import { UpdateCollectionDto } from './dto/update-collection.dto';
  import { AddCollectionWordDto } from './dto/add-collection-word.dto';
  
  type AuthenticatedRequest = Request & {
    user: { userId: number; email: string };
  };
  
  @Controller('collections')
  @UseGuards(AuthGuard('jwt'))
  export class CollectionsController {
    constructor(private readonly collectionsService: CollectionsService) {}
  
    // Получить системные и личные подборки
    @Get()
    findAll(@Req() req: AuthenticatedRequest) {
      return this.collectionsService.findAll(req.user.userId);
    }
  
    // Создать личную подборку
    @Post()
    create(
      @Req() req: AuthenticatedRequest,
      @Body() dto: CreateCollectionDto,
    ) {
      return this.collectionsService.create(req.user.userId, dto);
    }
  
    // Получить подборку с её словами
    @Get(':id')
    findOne(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
    ) {
      return this.collectionsService.findOne(req.user.userId, id);
    }
  
    // Изменить личную подборку
    @Patch(':id')
    update(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
      @Body() dto: UpdateCollectionDto,
    ) {
      return this.collectionsService.update(req.user.userId, id, dto);
    }
  
    // Удалить личную подборку
    @Delete(':id')
    remove(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
    ) {
      return this.collectionsService.remove(req.user.userId, id);
    }
  
    // Добавить значение слова в подборку
    @Post(':id/words')
    addWord(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
      @Body() dto: AddCollectionWordDto,
    ) {
      return this.collectionsService.addWord(
        req.user.userId,
        id,
        dto.meaningId,
      );
    }
  
    // Удалить значение слова из подборки
    @Delete(':id/words/:meaningId')
    removeWord(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
      @Param('meaningId', ParseIntPipe) meaningId: number,
    ) {
      return this.collectionsService.removeWord(
        req.user.userId,
        id,
        meaningId,
      );
    }
  
    // Добавить все слова подборки в личный список
    @Post(':id/add-all-to-study-list')
    addAllToStudyList(
      @Req() req: AuthenticatedRequest,
      @Param('id', ParseIntPipe) id: number,
    ) {
      return this.collectionsService.addAllToStudyList(
        req.user.userId,
        id,
      );
    }
  }
  