require('dotenv').config();
const prisma = require('../prisma');

const statements = [
  // Quotation
  `ALTER TABLE "Quotation" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "Quotation" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "Quotation_city_idx" ON "Quotation"("city")`,
  `CREATE INDEX IF NOT EXISTS "Quotation_cityId_idx" ON "Quotation"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'Quotation_cityId_fkey') THEN
       ALTER TABLE "Quotation" ADD CONSTRAINT "Quotation_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // DirectBooking
  `ALTER TABLE "DirectBooking" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "DirectBooking_city_idx" ON "DirectBooking"("city")`,
  `CREATE INDEX IF NOT EXISTS "DirectBooking_cityId_idx" ON "DirectBooking"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'DirectBooking_cityId_fkey') THEN
       ALTER TABLE "DirectBooking" ADD CONSTRAINT "DirectBooking_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // CustomerActivity
  `ALTER TABLE "CustomerActivity" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "CustomerActivity_city_idx" ON "CustomerActivity"("city")`,
  `CREATE INDEX IF NOT EXISTS "CustomerActivity_cityId_idx" ON "CustomerActivity"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'CustomerActivity_cityId_fkey') THEN
       ALTER TABLE "CustomerActivity" ADD CONSTRAINT "CustomerActivity_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // Lead
  `ALTER TABLE "Lead" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "Lead_cityId_idx" ON "Lead"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'Lead_cityId_fkey') THEN
       ALTER TABLE "Lead" ADD CONSTRAINT "Lead_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // RequirementAnalysis
  `ALTER TABLE "RequirementAnalysis" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "RequirementAnalysis" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "RequirementAnalysis_city_idx" ON "RequirementAnalysis"("city")`,
  `CREATE INDEX IF NOT EXISTS "RequirementAnalysis_cityId_idx" ON "RequirementAnalysis"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'RequirementAnalysis_cityId_fkey') THEN
       ALTER TABLE "RequirementAnalysis" ADD CONSTRAINT "RequirementAnalysis_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // MaterialRequirement
  `ALTER TABLE "MaterialRequirement" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "MaterialRequirement" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "MaterialRequirement_city_idx" ON "MaterialRequirement"("city")`,
  `CREATE INDEX IF NOT EXISTS "MaterialRequirement_cityId_idx" ON "MaterialRequirement"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'MaterialRequirement_cityId_fkey') THEN
       ALTER TABLE "MaterialRequirement" ADD CONSTRAINT "MaterialRequirement_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // LaborRequirement
  `ALTER TABLE "LaborRequirement" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "LaborRequirement" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "LaborRequirement_city_idx" ON "LaborRequirement"("city")`,
  `CREATE INDEX IF NOT EXISTS "LaborRequirement_cityId_idx" ON "LaborRequirement"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'LaborRequirement_cityId_fkey') THEN
       ALTER TABLE "LaborRequirement" ADD CONSTRAINT "LaborRequirement_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // RFQ
  `ALTER TABLE "RFQ" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "RFQ" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "RFQ_city_idx" ON "RFQ"("city")`,
  `CREATE INDEX IF NOT EXISTS "RFQ_cityId_idx" ON "RFQ"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'RFQ_cityId_fkey') THEN
       ALTER TABLE "RFQ" ADD CONSTRAINT "RFQ_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,

  // Project
  `ALTER TABLE "Project" ADD COLUMN IF NOT EXISTS "city" TEXT`,
  `ALTER TABLE "Project" ADD COLUMN IF NOT EXISTS "cityId" TEXT`,
  `CREATE INDEX IF NOT EXISTS "Project_city_idx" ON "Project"("city")`,
  `CREATE INDEX IF NOT EXISTS "Project_cityId_idx" ON "Project"("cityId")`,
  `DO $$ BEGIN
     IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'Project_cityId_fkey') THEN
       ALTER TABLE "Project" ADD CONSTRAINT "Project_cityId_fkey"
         FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE;
     END IF;
   END $$`,
];

const TABLES_WITH_CITY = [
  'ServiceRequest',
  'DirectBooking',
  'Lead',
  'CustomerActivity',
  'Quotation',
  'RequirementAnalysis',
  'MaterialRequirement',
  'LaborRequirement',
  'RFQ',
  'Project',
  'Vendor',
];

const PARTNER_TABLE = 'Partner';

async function backfill() {
  // 1. Propagate city snapshots from parent records where missing
  await prisma.$executeRawUnsafe(`
    UPDATE "Quotation" q
    SET "city" = r."city", "cityId" = r."cityId"
    FROM "ServiceRequest" r
    WHERE q."requestId" = r.id
      AND (q."city" IS NULL OR q."cityId" IS NULL)
      AND r."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "Lead" l
    SET "cityId" = c.id, "city" = c.name
    FROM "City" c
    WHERE l."cityId" IS NULL AND l."city" IS NOT NULL
      AND lower(l."city") = lower(c.name)
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "RequirementAnalysis" ra
    SET "city" = l."city", "cityId" = l."cityId"
    FROM "Lead" l
    WHERE ra."leadId" = l.id
      AND (ra."city" IS NULL OR ra."cityId" IS NULL)
      AND l."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "MaterialRequirement" mr
    SET "city" = ra."city", "cityId" = ra."cityId"
    FROM "RequirementAnalysis" ra
    WHERE mr."requirementAnalysisId" = ra.id
      AND (mr."city" IS NULL OR mr."cityId" IS NULL)
      AND ra."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "LaborRequirement" lr
    SET "city" = ra."city", "cityId" = ra."cityId"
    FROM "RequirementAnalysis" ra
    WHERE lr."requirementAnalysisId" = ra.id
      AND (lr."city" IS NULL OR lr."cityId" IS NULL)
      AND ra."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "RFQ" f
    SET "city" = mr."city", "cityId" = mr."cityId"
    FROM "MaterialRequirement" mr
    WHERE f."materialRequirementId" = mr.id
      AND (f."city" IS NULL OR f."cityId" IS NULL)
      AND mr."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "RFQ" f
    SET "city" = lr."city", "cityId" = lr."cityId"
    FROM "LaborRequirement" lr
    WHERE f."laborRequirementId" = lr.id
      AND (f."city" IS NULL OR f."cityId" IS NULL)
      AND lr."city" IS NOT NULL
  `);

  await prisma.$executeRawUnsafe(`
    UPDATE "Project" p
    SET "city" = l."city", "cityId" = l."cityId"
    FROM "Lead" l
    WHERE p."leadId" = l.id
      AND (p."city" IS NULL OR p."cityId" IS NULL)
      AND l."city" IS NOT NULL
  `);

  // 2. Canonicalize every city string + fill cityId from the City master
  const cities = await prisma.city.findMany({ select: { id: true, name: true } });
  for (const table of TABLES_WITH_CITY) {
    for (const city of cities) {
      await prisma.$executeRawUnsafe(
        `UPDATE "${table}" SET "city" = $1, "cityId" = $2
         WHERE lower(trim("city")) = lower($1)
           AND ("city" IS DISTINCT FROM $1 OR "cityId" IS DISTINCT FROM $2)`,
        city.name,
        city.id
      );
    }
  }

  for (const city of cities) {
    await prisma.$executeRawUnsafe(
      `UPDATE "${PARTNER_TABLE}" SET "cityName" = $1, "cityId" = $2
       WHERE lower(trim("cityName")) = lower($1)
         AND ("cityName" IS DISTINCT FROM $1 OR "cityId" IS DISTINCT FROM $2)`,
      city.name,
      city.id
    );
  }

  // 3. Fill city name from cityId when city string is missing
  for (const table of TABLES_WITH_CITY) {
    await prisma.$executeRawUnsafe(`
      UPDATE "${table}" t
      SET "city" = c.name
      FROM "City" c
      WHERE t."cityId" = c.id AND (t."city" IS NULL OR trim(t."city") = '')
    `);
  }
}

(async () => {
  console.log('Running additive migration for entity city links...');
  for (const sql of statements) {
    await prisma.$executeRawUnsafe(sql);
  }
  console.log(`Schema ready. Executed ${statements.length} additive statements.`);

  console.log('Backfilling city/cityId on existing records...');
  await backfill();

  const counts = {};
  for (const table of TABLES_WITH_CITY) {
    const rows = await prisma.$queryRawUnsafe(
      `SELECT COUNT(*)::int AS total,
              COUNT(*) FILTER (WHERE "cityId" IS NOT NULL)::int AS linked,
              COUNT(*) FILTER (WHERE "cityId" IS NULL AND "city" IS NOT NULL AND trim("city") <> '')::int AS unlinked
       FROM "${table}"`
    );
    counts[table] = rows[0];
  }
  const partnerRows = await prisma.$queryRawUnsafe(
    `SELECT COUNT(*)::int AS total,
            COUNT(*) FILTER (WHERE "cityId" IS NOT NULL)::int AS linked,
            COUNT(*) FILTER (WHERE "cityId" IS NULL AND "cityName" IS NOT NULL AND trim("cityName") <> '')::int AS unlinked
     FROM "Partner"`
  );
  counts.Partner = partnerRows[0];
  console.log('City link coverage:', counts);

  await prisma.$disconnect();
})().catch(async (e) => {
  console.error('Migration failed:', e);
  if (prisma) await prisma.$disconnect();
  process.exit(1);
});
