const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

// City-scoped coupon/offer templates
function buildCityOffers(city) {
  const prefix = city.toUpperCase().replace(/[^A-Z0-9]/g, '');
  const homeImg = 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=1200&q=80';
  const electricalImg = 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=1200&q=80';
  const waterproofImg = 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=1200&q=80';
  const adventureImg = 'https://images.unsplash.com/photo-1501555088652-021faa106b9b?auto=format&fit=crop&w=1200&q=80';

  return [
    {
      title: `${city} Home Services Fest`,
      subtitle: `Flat 20% off on home services in ${city}`,
      category: 'Home Services',
      section: 'services',
      discount: '20% OFF',
      code: `${prefix}HOME20`,
      badge: 'CITY SPECIAL',
      imageUrl: homeImg,
      minAmount: 499,
      validTill: '2026-12-31',
      targetRoute: '',
      terms: `Valid on home service bookings in ${city} only. Max discount ₹1,000.`,
      cities: [city],
      order: 1,
      isActive: true,
    },
    {
      title: `${city} Repair Saver`,
      subtitle: `Flat ₹200 off on repairs above ₹499 in ${city}`,
      category: 'Repairs',
      section: 'services',
      discount: '₹200 OFF',
      code: `${prefix}FIX200`,
      badge: 'FLAT ₹200',
      imageUrl: electricalImg,
      minAmount: 499,
      validTill: '2026-12-31',
      targetRoute: '',
      terms: `Valid on home service bookings in ${city} only.`,
      cities: [city],
      order: 2,
      isActive: true,
    },
    {
      title: `${city} Waterproofing Special`,
      subtitle: `15% off on terrace & leakage waterproofing in ${city}`,
      category: 'Waterproofing',
      section: 'services',
      discount: '15% OFF',
      code: `${prefix}WATER15`,
      badge: '15% OFF',
      imageUrl: waterproofImg,
      minAmount: 999,
      validTill: '2026-12-31',
      targetRoute: 'service:Water Leakage Solutions',
      terms: `Valid on waterproofing services in ${city} only. Max discount ₹1,500.`,
      cities: [city],
      order: 3,
      isActive: true,
    },
    {
      title: `${city} Adventure Deals`,
      subtitle: `Flat 15% off on adventure experiences from ${city}`,
      category: 'Adventure',
      section: 'adventure',
      discount: '15% OFF',
      code: `${prefix}ADV15`,
      badge: 'ADVENTURE',
      imageUrl: adventureImg,
      minAmount: 500,
      validTill: '2026-12-31',
      targetRoute: 'adventure',
      terms: `Valid on adventure bookings from ${city} only.`,
      cities: [city],
      order: 1,
      isActive: true,
    },
  ];
}

// City-exclusive local services & subservices (so services/subservices vary by city)
const localServices = [
  {
    code: 'BHILWARA_TEXTILE_INDUSTRIAL',
    name: 'Textile & Industrial Maintenance',
    description: 'Specialized electrical, roofing & fire-safety maintenance for textile units, godowns and showrooms in Bhilwara.',
    icon: 'https://cdn-icons-png.flaticon.com/512/2910/2910795.png',
    imageUrl: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80',
    rating: 4.8,
    cities: ['Bhilwara'],
    subServices: [
      {
        titleEn: 'Textile Loom & Motor Rewinding',
        desc: 'Motor rewinding, panel repair & loom wiring for Bhilwara textile units.',
        image: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=800&q=80',
        checklist: ['Certified industrial electrician', 'Load & safety inspection', '90-day service warranty'],
      },
      {
        titleEn: 'Mill Shed & Godown Waterproofing',
        desc: 'Roof sheet sealing, gutter repair & waterproof coating for mills and godowns in Bhilwara.',
        image: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80',
        checklist: ['Site leakage audit', 'Roof & gutter sealing', 'Monsoon-ready finish'],
      },
      {
        titleEn: 'Factory Fire Safety & Earthing Audit',
        desc: 'Electrical load audit, earthing test & fire-safety inspection for Bhilwara industrial units.',
        image: 'https://images.unsplash.com/photo-1558494949-ef010cbdcc31?auto=format&fit=crop&w=800&q=80',
        checklist: ['Earthing resistance test', 'MCB & panel audit', 'Safety compliance report'],
      },
    ],
  },
  {
    code: 'UDAIPUR_HERITAGE_CARE',
    name: 'Heritage Villa & Haveli Care',
    description: 'Restoration, waterproofing and stone care for havelis, villas and heritage homes in Udaipur.',
    icon: 'https://cdn-icons-png.flaticon.com/512/2413/2413004.png',
    imageUrl: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
    rating: 4.9,
    cities: ['Udaipur'],
    subServices: [
      {
        titleEn: 'Haveli Lime Plaster & Stone Polishing',
        desc: 'Traditional lime plaster repair and marble/stone polishing for Udaipur heritage homes.',
        image: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
        checklist: ['Heritage surface assessment', 'Lime plaster restoration', 'Stone polish & sealant'],
      },
      {
        titleEn: 'Lake-facing Villa Waterproofing',
        desc: 'Terrace, balcony and facade waterproofing for lake-facing villas in Udaipur.',
        image: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80',
        checklist: ['Moisture & seepage audit', 'Facade & terrace coating', 'Monsoon protection warranty'],
      },
      {
        titleEn: 'Heritage Wood & Jharokha Restoration',
        desc: 'Wooden doors, windows and jharokha restoration for Udaipur havelis.',
        image: 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=800&q=80',
        checklist: ['Wood condition inspection', 'Termite & polish treatment', 'Hand-carved detailing'],
      },
    ],
  },
  {
    code: 'JAIPUR_MARBLE_STONE_CARE',
    name: 'Marble & Sandstone Care',
    description: 'Marble polishing, sandstone facade care and carving restoration for homes in Jaipur.',
    icon: 'https://cdn-icons-png.flaticon.com/512/1607/1607898.png',
    imageUrl: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
    rating: 4.8,
    cities: ['Jaipur'],
    subServices: [
      {
        titleEn: 'Marble Floor Polishing & Restoration',
        desc: 'Diamond polishing, stain removal & gloss restoration for marble floors in Jaipur homes.',
        image: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
        checklist: ['Surface scratch assessment', 'Diamond polishing', 'Protective sealing'],
      },
      {
        titleEn: 'Sandstone Facade Cleaning & Sealing',
        desc: 'Deep cleaning and weather sealing for sandstone facades in Jaipur.',
        image: 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?auto=format&fit=crop&w=800&q=80',
        checklist: ['Facade inspection', 'Pressure & chemical cleaning', 'Weather sealant coat'],
      },
      {
        titleEn: 'Jharokha & Stone Carving Repair',
        desc: 'Repair and restoration of carved jharokhas, pillars and stone detailing in Jaipur.',
        image: 'https://images.unsplash.com/photo-1503387762-592deb58ef4e?auto=format&fit=crop&w=800&q=80',
        checklist: ['Stone carving survey', 'Crack & chip repair', 'Matching stone finish'],
      },
    ],
  },
  {
    code: 'JODHPUR_DESERT_COOLING',
    name: 'Desert Cooling & Water Care',
    description: 'Air cooler service, roof cooling insulation and hard-water tank care for homes in Jodhpur.',
    icon: 'https://cdn-icons-png.flaticon.com/512/3100/3100570.png',
    imageUrl: 'https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=800&q=80',
    rating: 4.8,
    cities: ['Jodhpur'],
    subServices: [
      {
        titleEn: 'Air Cooler Deep Service & Repair',
        desc: 'Cooler pump, motor, cooling pad & wiring service for Jodhpur summers.',
        image: 'https://images.unsplash.com/photo-1585704032915-c3400ca199e7?auto=format&fit=crop&w=800&q=80',
        checklist: ['Pump & motor check', 'Cooling pad replacement', 'Full water tank cleaning'],
      },
      {
        titleEn: 'Roof Cooling & Thermal Insulation',
        desc: 'Reflective roof coating and thermal insulation to reduce indoor heat in Jodhpur.',
        image: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80',
        checklist: ['Roof heat survey', 'Reflective cooling coat', 'Waterproof top layer'],
      },
      {
        titleEn: 'Hard Water RO & Tank Descaling',
        desc: 'Hard-water scaling removal, RO service and tank cleaning for Jodhpur homes.',
        image: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=800&q=80',
        checklist: ['Hardness test', 'RO filter & membrane service', 'Tank descaling & sanitization'],
      },
    ],
  },
];

// City-exclusive subservices under existing shared services, so the same
// service exposes different subservices depending on the selected city.
const citySubServices = [
  {
    serviceCode: 'PLUMBING_ELECTRICAL',
    cities: ['Bhilwara'],
    titleEn: 'Textile Unit Motor & Panel Rewiring',
    titleHi: 'टेक्सटाइल यूनिट मोटर और पैनल रीवायरिंग',
    desc: 'Heavy-load motor rewiring, MCB panel repair and loom power-line fixing for Bhilwara textile units.',
    image: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=800&q=80',
    checklist: ['Certified industrial electrician', 'Load & earthing inspection', '90-day service warranty'],
  },
  {
    serviceCode: 'WATER_TANK_CLEANING',
    cities: ['Bhilwara'],
    titleEn: 'Bhilwara Hard-Water Tank Descaling',
    titleHi: 'भीलवाड़ा हार्ड-वाटर टैंक डिस्केलिंग',
    desc: 'Mineral scaling removal, tank sanitization and overhead tank cleaning for hard water in Bhilwara.',
    image: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=800&q=80',
    checklist: ['Tank sludge & scale removal', 'Food-grade sanitization', 'Hard-water inlet check'],
  },
  {
    serviceCode: 'WATER_LEAKAGE',
    cities: ['Udaipur'],
    titleEn: 'Lake-Facing Villa Terrace Waterproofing',
    titleHi: 'झील किनारे विला टैरेस वॉटरप्रूफिंग',
    desc: 'Terrace, balcony and facade waterproofing for moisture-prone lake-facing villas in Udaipur.',
    image: 'https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80',
    checklist: ['Seepage & moisture audit', 'Terrace & facade coating', 'Monsoon protection warranty'],
  },
  {
    serviceCode: 'PAINTING_WALL_REPAIR',
    cities: ['Jaipur'],
    titleEn: 'Sandstone Facade Cleaning & Sealing',
    titleHi: 'सैंडस्टोन फसाड क्लीनिंग और सीलिंग',
    desc: 'Deep cleaning and weather sealing for sandstone facades in Jaipur homes.',
    image: 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?auto=format&fit=crop&w=800&q=80',
    checklist: ['Facade inspection', 'Pressure & chemical cleaning', 'Weather sealant coat'],
  },
  {
    serviceCode: 'WATER_TANK_CLEANING',
    cities: ['Jodhpur'],
    titleEn: 'Hard Water RO & Tank Descaling',
    titleHi: 'हार्ड वाटर RO और टैंक डिस्केलिंग',
    desc: 'Hard-water scaling removal, RO service and tank cleaning for Jodhpur homes.',
    image: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=800&q=80',
    checklist: ['Hardness test', 'RO filter & membrane service', 'Tank descaling & sanitization'],
  },
];

async function main() {
  console.log('🌱 Seeding city-scoped offers and local services...');

  let cities = await prisma.city.findMany({
    where: { isActive: true },
    select: { name: true },
    orderBy: { name: 'asc' },
  });
  let cityNames = cities.map((c) => c.name);
  if (cityNames.length === 0) {
    cityNames = ['Bhilwara', 'Dehradun', 'Jaipur', 'Jaisalmer', 'Jodhpur', 'Rishikesh', 'Udaipur'];
  }

  // ---- Offers ----
  const allOffers = cityNames.flatMap((city) => buildCityOffers(city));
  const allCodes = allOffers.map((o) => o.code);
  await prisma.offer.deleteMany({ where: { code: { in: allCodes } } });
  for (const offer of allOffers) {
    await prisma.offer.create({ data: offer });
  }
  console.log(`✅ Seeded ${allOffers.length} city-scoped offers across ${cityNames.length} cities`);

  // ---- City-specific services & subservices ----
  for (const def of localServices) {
    const service = await prisma.service.upsert({
      where: { code: def.code },
      update: {
        name: def.name,
        description: def.description,
        icon: def.icon,
        iconImage: def.icon,
        imageUrl: def.imageUrl,
        rating: def.rating,
        cities: def.cities,
        isActive: true,
      },
      create: {
        code: def.code,
        name: def.name,
        description: def.description,
        icon: def.icon,
        iconImage: def.icon,
        imageUrl: def.imageUrl,
        rating: def.rating,
        cities: def.cities,
        isActive: true,
      },
    });

    for (const sub of def.subServices) {
      const existing = await prisma.subService.findFirst({
        where: { serviceId: service.id, titleEn: sub.titleEn },
      });
      const data = {
        serviceId: service.id,
        titleEn: sub.titleEn,
        desc: sub.desc,
        image: sub.image,
        checklist: sub.checklist,
        visitingCharge: 199,
        bookNowEnabled: true,
        getQuoteEnabled: true,
        isActive: true,
        cities: def.cities,
      };
      if (existing) {
        await prisma.subService.update({ where: { id: existing.id }, data });
      } else {
        await prisma.subService.create({ data });
      }
    }
    console.log(`   • ${def.name} (${def.cities.join(', ')}) with ${def.subServices.length} subservices`);
  }

  // ---- City-exclusive subservices under shared services ----
  for (const sub of citySubServices) {
    const service = await prisma.service.findUnique({ where: { code: sub.serviceCode } });
    if (!service) {
      console.warn(`   ! Skipping subservice "${sub.titleEn}" (service ${sub.serviceCode} not found)`);
      continue;
    }
    const existing = await prisma.subService.findFirst({
      where: { serviceId: service.id, titleEn: sub.titleEn },
    });
    const data = {
      serviceId: service.id,
      titleEn: sub.titleEn,
      titleHi: sub.titleHi,
      desc: sub.desc,
      image: sub.image,
      checklist: sub.checklist,
      visitingCharge: 199,
      bookNowEnabled: true,
      getQuoteEnabled: true,
      isActive: true,
      cities: sub.cities,
    };
    if (existing) {
      await prisma.subService.update({ where: { id: existing.id }, data });
    } else {
      await prisma.subService.create({ data });
    }
    console.log(`   • Subservice "${sub.titleEn}" under ${service.name} (${sub.cities.join(', ')})`);
  }

  console.log('✅ City-scoped offer & service seeding complete!');
}

main()
  .catch((e) => {
    console.error('❌ Error seeding city content:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
