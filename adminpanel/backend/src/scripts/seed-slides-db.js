const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

const demoSlides = [
  // ============================================================
  // HIPRO / SERVICES SECTION
  // ============================================================
  {
    title: 'Home Waterproofing',
    subtitle: 'Stop leaks with expert waterproofing solutions',
    imageUrl: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Water Leakage Solutions',
    badgeText: 'SERVICES',
    section: 'services',
    order: 1,
    isActive: true,
  },
  {
    title: 'Civil Construction',
    subtitle: 'RCC slab, beam casting & structural repairs',
    imageUrl: 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Civil Construction',
    badgeText: 'SERVICES',
    section: 'services',
    order: 2,
    isActive: true,
  },
  {
    title: 'Electrical & Wiring',
    subtitle: 'Short circuit, MCB trip & rewiring experts',
    imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Electrical & Wiring',
    badgeText: 'SERVICES',
    section: 'services',
    order: 3,
    isActive: true,
  },
  {
    title: 'Plumbing & Drains',
    subtitle: 'Leak detection, pipe repair & hydro-jet cleaning',
    imageUrl: 'https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Plumbing & Drains',
    badgeText: 'SERVICES',
    section: 'services',
    order: 4,
    isActive: true,
  },
  {
    title: 'Painting & Wall Finish',
    subtitle: 'Interior emulsion & exterior weathercoat',
    imageUrl: 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'service:Painting & Wall Finish',
    badgeText: 'SERVICES',
    section: 'services',
    order: 5,
    isActive: true,
  },

  // ============================================================
  // FRESHINBASKET SECTION
  // ============================================================
  {
    title: 'Fresh Farm Produce',
    subtitle: 'Delivered Fresh To Your Doorstep in 25-30 Mins',
    imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket',
    badgeText: 'GROCERY',
    section: 'freshinbasket',
    order: 1,
    isActive: true,
  },
  {
    title: 'Organic Vegetables',
    subtitle: '100% organic farm-to-table vegetables',
    imageUrl: 'https://images.unsplash.com/photo-1517927105623-ac5c51e90f0b?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=vegetables',
    badgeText: 'VEGETABLES',
    section: 'freshinbasket',
    order: 2,
    isActive: true,
  },
  {
    title: 'Fresh Fruits',
    subtitle: 'Seasonal fruits delivered daily',
    imageUrl: 'https://images.unsplash.com/photo-1561627604-be77e85197b7?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=fruits',
    badgeText: 'FRUITS',
    section: 'freshinbasket',
    order: 3,
    isActive: true,
  },
  {
    title: 'Dairy & Milk Products',
    subtitle: 'Fresh milk, paneer, curd & butter',
    imageUrl: 'https://images.unsplash.com/photo-1520903472027-1d8895836953?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'freshinbasket?category=dairy',
    badgeText: 'DAIRY',
    section: 'freshinbasket',
    order: 4,
    isActive: true,
  },

  // ============================================================
  // ADVENTURE SECTION
  // ============================================================
  {
    title: 'Paragliding Adventures',
    subtitle: 'Soar high above the hills with certified pilots',
    imageUrl: 'https://images.unsplash.com/photo-1501555088652-021faa106b9b?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 1,
    isActive: true,
  },
  {
    title: 'Desert Safari',
    subtitle: 'Dune bashing & camel rides in the golden sands',
    imageUrl: 'https://images.unsplash.com/photo-1469524821312-03cd0f014327?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 2,
    isActive: true,
  },
  {
    title: 'River Rafting',
    subtitle: 'White water rafting on wild rivers',
    imageUrl: 'https://images.unsplash.com/photo-15303744861-31e87786297e?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 3,
    isActive: true,
  },
  {
    title: 'Camping & Bonfire',
    subtitle: 'Overnight camping under the stars',
    imageUrl: 'https://images.unsplash.com/photo-1475745986176-37947f95b492?auto=format&fit=crop&w=1200&q=80',
    targetRoute: 'adventure',
    badgeText: 'ADVENTURE',
    section: 'adventure',
    order: 4,
    isActive: true,
  }
];

async function main() {
  console.log('🌱 Seeding slides into cloud database...');

  // Clear existing slides
  await prisma.slide.deleteMany({});

  // Insert all slides
  for (const slide of demoSlides) {
    await prisma.slide.create({
      data: slide,
    });
  }

  const count = await prisma.slide.count();
  console.log(`✅ Seeded ${count} slides into cloud database!`);
  console.log(`   • Services: ${demoSlides.filter(s => s.section === 'services').length}`);
  console.log(`   • FreshInBasket: ${demoSlides.filter(s => s.section === 'freshinbasket').length}`);
  console.log(`   • Adventure: ${demoSlides.filter(s => s.section === 'adventure').length}`);
}

main()
  .catch((e) => {
    console.error('❌ Error seeding slides:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
