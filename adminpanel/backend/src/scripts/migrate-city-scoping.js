require('dotenv').config();
const prisma = require('../prisma');

const statements = [
  // Slide -> city scoping
  `ALTER TABLE "Slide" ADD COLUMN IF NOT EXISTS "cities" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[]`,

  // ServiceRequest -> city name snapshot
  `ALTER TABLE "ServiceRequest" ADD COLUMN IF NOT EXISTS "city" TEXT`,

  // Offer table
  `CREATE TABLE IF NOT EXISTS "Offer" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "subtitle" TEXT NOT NULL DEFAULT '',
    "category" TEXT NOT NULL DEFAULT '',
    "section" TEXT NOT NULL DEFAULT 'services',
    "discount" TEXT NOT NULL DEFAULT '',
    "code" TEXT NOT NULL,
    "badge" TEXT NOT NULL DEFAULT '',
    "imageUrl" TEXT NOT NULL DEFAULT '',
    "minAmount" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "validTill" TEXT NOT NULL DEFAULT '',
    "targetRoute" TEXT NOT NULL DEFAULT '',
    "terms" TEXT NOT NULL DEFAULT '',
    "cities" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "order" INTEGER NOT NULL DEFAULT 0,
    "isActive" BOOLEAN NOT NULL DEFAULT TRUE,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "Offer_pkey" PRIMARY KEY ("id")
  )`,
  `CREATE INDEX IF NOT EXISTS "Offer_code_idx" ON "Offer"("code")`,
  `CREATE INDEX IF NOT EXISTS "Offer_section_idx" ON "Offer"("section")`,
  `CREATE INDEX IF NOT EXISTS "Offer_isActive_idx" ON "Offer"("isActive")`,

  // CouponRedemption table
  `CREATE TABLE IF NOT EXISTS "CouponRedemption" (
    "id" TEXT NOT NULL,
    "couponCode" TEXT NOT NULL,
    "userId" TEXT,
    "phone" TEXT,
    "email" TEXT,
    "orderId" TEXT,
    "bookingNumber" TEXT,
    "quotationId" TEXT,
    "redeemedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "CouponRedemption_pkey" PRIMARY KEY ("id")
  )`,
  `CREATE INDEX IF NOT EXISTS "CouponRedemption_couponCode_idx" ON "CouponRedemption"("couponCode")`,

  // Backfill city on legacy ServiceRequest rows (from linked Lead, else prior default Bhilwara)
  `UPDATE "ServiceRequest" sr
   SET "city" = COALESCE(
     (SELECT l."city" FROM "Lead" l WHERE l."originalRequestId" = sr."id" LIMIT 1),
     'Bhilwara'
   )
   WHERE sr."city" IS NULL`,

  // Link cityId from City master where possible
  `UPDATE "ServiceRequest" sr
   SET "cityId" = c."id"
   FROM "City" c
   WHERE sr."cityId" IS NULL AND LOWER(sr."city") = LOWER(c."name")`,
];

(async () => {
  console.log('Running safe additive city-scoping migration...');
  for (const sql of statements) {
    await prisma.$executeRawUnsafe(sql);
  }
  console.log(`Done. Executed ${statements.length} statements safely.`);

  const offersCount = await prisma.offer.count();
  const redemptionsCount = await prisma.couponRedemption.count();
  const slideCols = await prisma.$queryRawUnsafe(
    "SELECT column_name FROM information_schema.columns WHERE table_name='Slide' AND column_name='cities'"
  );
  const reqCityCols = await prisma.$queryRawUnsafe(
    "SELECT column_name FROM information_schema.columns WHERE table_name='ServiceRequest' AND column_name='city'"
  );
  console.log('Slide.cities present:', slideCols.length > 0);
  console.log('ServiceRequest.city present:', reqCityCols.length > 0);
  console.log('Offer rows:', offersCount, '| CouponRedemption rows:', redemptionsCount);

  await prisma.$disconnect();
})().catch(async (e) => {
  console.error('Migration failed:', e);
  await prisma.$disconnect();
  process.exit(1);
});
