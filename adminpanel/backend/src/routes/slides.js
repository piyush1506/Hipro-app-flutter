const express = require('express');
const router = express.Router();
const { authenticate, requireAdmin } = require('../middleware/auth');
const prisma = require('../prisma');
const { resolveCity, resolveCityList, cityMatches } = require('../utils/city');

function normalizeSection(raw) {
  const sec = String(raw || '').toLowerCase().trim();
  if (sec === 'service') return 'services';
  if (sec === 'ent' || sec === 'entertainment') return 'adventure';
  if (sec === 'grocery') return 'freshinbasket';
  return sec;
}

// GET /api/v1/slides - Public endpoint for mobile app (Active slides, city-scoped)
router.get('/', async (req, res) => {
  try {
    const { section, city } = req.query;
    const normalizedSection = section ? normalizeSection(section) : '';

    const where = {
      isActive: true,
      ...(normalizedSection ? { section: normalizedSection } : {}),
    };

    let slides = await prisma.slide.findMany({
      where,
      orderBy: { order: 'asc' },
    });

    // City scoping: slides with empty cities apply everywhere, otherwise only matching city
    if (city && String(city).trim() && String(city).trim().toLowerCase() !== 'all') {
      const resolved = await resolveCity(city);
      const cityName = resolved.name || String(city).trim();
      slides = slides.filter((s) => cityMatches(s.cities, cityName));
    }

    res.json({
      success: true,
      data: slides,
    });
  } catch (error) {
    console.error('Error fetching slides:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch slides',
    });
  }
});

// GET /api/v1/slides/admin - List all slides for admin panel
router.get('/admin', authenticate, requireAdmin, async (req, res) => {
  try {
    const slides = await prisma.slide.findMany({
      orderBy: { order: 'asc' },
    });
    res.json({
      success: true,
      data: slides,
    });
  } catch (error) {
    console.error('Error fetching admin slides:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch admin slides',
    });
  }
});

// POST /api/v1/slides/admin - Create a new slide
router.post('/admin', authenticate, requireAdmin, async (req, res) => {
  try {
    const { title, subtitle, imageUrl, targetRoute, badgeText, section, order, isActive, cities } = req.body;

    if (!title || !imageUrl) {
      return res.status(400).json({
        success: false,
        message: 'Title and Image URL are required',
      });
    }

    const parsedCities = cities !== undefined ? await resolveCityList(cities) : [];

    const newSlide = await prisma.slide.create({
      data: {
        title: title.trim(),
        subtitle: (subtitle || '').trim() || null,
        imageUrl: imageUrl.trim(),
        targetRoute: (targetRoute || '').trim(),
        badgeText: (badgeText || '').trim().toUpperCase(),
        section: normalizeSection(section) || 'services',
        cities: parsedCities,
        isActive: isActive !== false,
        order: typeof order === 'number' ? order : Number(order) || 0,
      },
    });

    res.status(201).json({
      success: true,
      message: 'Slide created successfully',
      data: newSlide,
    });
  } catch (error) {
    console.error('Error creating slide:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to create slide',
    });
  }
});

// PUT /api/v1/slides/admin/:id - Update an existing slide
router.put('/admin/:id', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { title, subtitle, imageUrl, targetRoute, badgeText, section, order, isActive, cities } = req.body;

    const existing = await prisma.slide.findUnique({ where: { id } });
    if (!existing) {
      return res.status(404).json({
        success: false,
        message: 'Slide not found',
      });
    }

    const updated = await prisma.slide.update({
      where: { id },
      data: {
        title: title !== undefined ? title.trim() : existing.title,
        subtitle: subtitle !== undefined ? (subtitle.trim() || null) : existing.subtitle,
        imageUrl: imageUrl !== undefined ? imageUrl.trim() : existing.imageUrl,
        targetRoute: targetRoute !== undefined ? targetRoute.trim() : existing.targetRoute,
        badgeText: badgeText !== undefined ? badgeText.trim().toUpperCase() : existing.badgeText,
        section: section !== undefined ? (normalizeSection(section) || existing.section) : existing.section,
        cities: cities !== undefined ? await resolveCityList(cities) : existing.cities,
        isActive: isActive !== undefined ? Boolean(isActive) : existing.isActive,
        order: order !== undefined ? Number(order) : existing.order,
      },
    });

    res.json({
      success: true,
      message: 'Slide updated successfully',
      data: updated,
    });
  } catch (error) {
    console.error('Error updating slide:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to update slide',
    });
  }
});

// DELETE /api/v1/slides/admin/:id - Delete a slide
router.delete('/admin/:id', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;

    const existing = await prisma.slide.findUnique({ where: { id } });
    if (!existing) {
      return res.status(404).json({
        success: false,
        message: 'Slide not found',
      });
    }

    await prisma.slide.delete({ where: { id } });

    res.json({
      success: true,
      message: 'Slide deleted successfully',
    });
  } catch (error) {
    console.error('Error deleting slide:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to delete slide',
    });
  }
});

// Root aliases for convenience (e.g. POST /api/v1/slides)
router.post('/', authenticate, requireAdmin, (req, res, next) => {
  req.url = '/admin';
  router.handle(req, res, next);
});

router.put('/:id', authenticate, requireAdmin, (req, res, next) => {
  req.url = `/admin/${req.params.id}`;
  router.handle(req, res, next);
});

router.delete('/:id', authenticate, requireAdmin, (req, res, next) => {
  req.url = `/admin/${req.params.id}`;
  router.handle(req, res, next);
});

module.exports = router;
