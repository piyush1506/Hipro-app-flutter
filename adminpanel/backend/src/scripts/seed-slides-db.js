const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

// Base slide templates (customized per city so slides vary by city)
const slideTemplates = [
  // ============================================================
  // HIPRO / SERVICES SECTION
  // ============================================================
  {
    title: (city) => `Home Waterproofing in ${city}`,
    subtitle: (city) => `Stop leaks with expert waterproofing solutions across ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Water Leakage Solutions',
    badgeText: 'SERVICES',
    section: 'services',
    order: 1,
  },
  {
    title: (city) => `Civil Construction in ${city}`,
    subtitle: (city) => `RCC slab, beam casting & structural repairs in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Civil Construction',
    badgeText: 'SERVICES',
    section: 'services',
    order: 2,
  },
  {
    title: (city) => `Electrical & Wiring in ${city}`,
    subtitle: (city) => `Short circuit, MCB trip & rewiring experts in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Electrical & Wiring',
    badgeText: 'SERVICES',
    section: 'services',
    order: 3,
  },
  {
    title: (city) => `Plumbing & Drains in ${city}`,
    subtitle: (city) => `Leak detection, pipe repair & hydro-jet cleaning in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Plumbing & Drains',
    badgeText: 'SERVICES',
    section: 'services',
    order: 4,
  },
  {
    title: (city) => `Painting & Wall Finish in ${city}`,
    subtitle: (city) => `Interior emulsion & exterior weathercoat in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Painting & Wall Finish',
    badgeText: 'SERVICES',
    section: 'services',
    order: 5,
  },

  // ============================================================
  // FRESHINBASKET SECTION
  // ============================================================
  {
    title: (city) => `Fresh Farm Produce in ${city}`,
    subtitle: (city) => `Delivered fresh to your doorstep in ${city} in 25-30 mins`,
    imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket',
    badgeText: 'GROCERY',
    section: 'freshinbasket',
    order: 1,
  },
  {
    title: (city) => `Organic Vegetables in ${city}`,
    subtitle: (city) => `100% organic farm-to-table vegetables in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1517927105623-ac5c51e90f0b?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=vegetables',
    badgeText: 'VEGETABLES',
    section: 'freshinbasket',
    order: 2,
  },
  {
    title: (city) => `Fresh Fruits in ${city}`,
    subtitle: (city) => `Seasonal fruits delivered daily in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1561627604-be77e85197b7?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=fruits',
    badgeText: 'FRUITS',
    section: 'freshinbasket',
    order: 3,
  },
  {
    title: (city) => `Dairy & Milk Products in ${city}`,
    subtitle: (city) => `Fresh milk, paneer, curd & butter in ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1520903472027-1d8895836953?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=dairy',
    badgeText: 'DAIRY',
    section: 'freshinbasket',
    order: 4,
  },

  // ============================================================
  // ADVENTURE SECTION
  // ============================================================
  {
    title: (city) => `Paragliding & Adventure Sports in ${city}`,
    subtitle: (city) => `Soar high with certified pilots & guided adventure trips from ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1501555088652-021faa106b9b?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 1,
  },
  {
    title: (city) => `Desert Safari from ${city}`,
    subtitle: (city) => `Dune bashing & camel rides in the golden sands near ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1469524821312-03cd0f014327?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 2,
  },
  {
    title: (city) => `River Rafting Getaways from ${city}`,
    subtitle: (city) => `White water rafting on wild rivers accessible from ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-15303744861-31e87786297e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 3,
  },
  {
    title: (city) => `Camping & Bonfire Nights in ${city}`,
    subtitle: (city) => `Overnight camping under the stars around ${city}`,
    imageUrl: 'https://images.unsplash.com/photo-1475745986176-37947f95b492?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 4,
  },
];

async function main() {
  console.log('🌱 Seeding city-scoped slides into cloud database...');

  let cities = await prisma.city.findMany({
    where: { isActive: true },
    select: { name: true },
    orderBy: { name: 'asc' },
  });
  let cityNames = cities.map((c) => c.name);
  if (cityNames.length === 0) {
    cityNames = ['Bhilwara', 'Dehradun', 'Jaipur', 'Jaisalmer', 'Jodhpur', 'Rishikesh', 'Udaipur'];
  }

  // Replace the demo slide set with city-specific slides
  await prisma.slide.deleteMany({});

  let total = 0;
  for (const city of cityNames) {
    for (const tpl of slideTemplates) {
      await prisma.slide.create({
        data: {
          title: tpl.title(city),
          subtitle: tpl.subtitle(city),
          imageUrl: tpl.imageUrl,
          targetRoute: tpl.targetRoute,
          badgeText: tpl.badgeText,
          section: tpl.section,
          cities: [city],
          order: tpl.order,
          isActive: true,
        },
      });
      total++;
    }
  }

  console.log(`✅ Seeded ${total} slides across ${cityNames.length} cities!`);
  for (const city of cityNames) {
    const count = await prisma.slide.count({ where: { cities: { has: city } } });
    console.log(`   • ${city}: ${count} slides`);
  }
}

main()
  .catch((e) => {
    console.error('❌ Error seeding slides:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
