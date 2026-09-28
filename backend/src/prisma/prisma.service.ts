import { Injectable, OnModuleDestroy } from '@nestjs/common';
import postgres from '@prisma/orm-postgres/runtime';

const contractJson = require('../../prisma/contract.json');

@Injectable()
export class PrismaService implements OnModuleDestroy {
  readonly db = postgres({
    contractJson,
    url: process.env.DATABASE_URL!,
  });

  async onModuleDestroy() {
    await this.db.close();
  }
}