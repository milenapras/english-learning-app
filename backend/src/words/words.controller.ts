
import { Controller, Get, Query } from '@nestjs/common';
import { WordsService } from './words.service';
import { FindWordsQueryDto } from './dto/find-words-query.dto';

@Controller('words')
export class WordsController {
  constructor(private readonly wordsService: WordsService) {}

  @Get()
  findAll(@Query() query: FindWordsQueryDto) {
    return this.wordsService.findAll(query);
  }
}
