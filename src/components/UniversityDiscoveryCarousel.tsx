import React, { useState, useEffect, useRef, useMemo, lazy, Suspense } from 'react';
import { 
  Sparkles, 
  ChevronLeft, 
  ChevronRight, 
  Pause, 
  Play, 
  Bookmark, 
  Layers, 
  ArrowRight,
  CheckCircle2,
  MapPin,
  Pencil,
  Trash2,
  Plus
} from 'lucide-react';
import { useUniKhoj } from '../context/UniKhojContext.tsx';
import { University } from '../types/index.ts';
import { UniversityLogo } from './UniversityLogo.tsx';
import { CountryFlag } from './CountryFlag.tsx';
import {
  formatRankingBadge,
  formatYearlyFeeDisplayUSD,
  getCountryByCode,
  isIndiaCountry,
  resolveUniversityCountryCode
} from '../utils/countryCatalog.ts';
import { optimizeImageUrl } from '../utils/performanceOptimization.ts';

const UniversityEditModal = lazy(() =>
  import('./admin/modals/UniversityEditModal.tsx').then((m) => ({ default: m.UniversityEditModal }))
);

export const UniversityDiscoveryCarousel: React.FC = () => {
  const { 
    universities, 
    setSelectedUniForModal, 
    addToCompare, 
    compareList,
    savedUniversities, 
    toggleSaveUniversity,
    startAdmissionInquiry,
    setActiveTab,
    isAdmin,
    addUniversity,
    updateUniversity,
    deleteUniversity
  } = useUniKhoj();

  const [currentIndex, setCurrentIndex] = useState(0);
  const [isPlaying, setIsPlaying] = useState(true);
  const [itemsPerView, setItemsPerView] = useState(1);
  const [editingUniversity, setEditingUniversity] = useState<University | null | undefined>(undefined);
  const touchStartX = useRef<number | null>(null);
  const touchEndX = useRef<number | null>(null);

  // Responsive itemsPerView listener
  useEffect(() => {
    const updateItemsPerView = () => {
      if (window.innerWidth >= 1024) {
        setItemsPerView(3);
      } else if (window.innerWidth >= 640) {
        setItemsPerView(2);
      } else {
        setItemsPerView(1);
      }
    };

    updateItemsPerView();
    window.addEventListener('resize', updateItemsPerView);
    return () => window.removeEventListener('resize', updateItemsPerView);
  }, []);

  // Render ALL published featured universities across every country (no India-only filter or .slice(0, 6) cap)
  // so every campus marked Featured in the backend stays synced with the Discover view.
  const featuredUniversities = useMemo(() => {
    const published = universities.filter(
      (u) => !u.publishStatus || u.publishStatus === 'published'
    );
    const pinnedFeatured = published
      .filter((u) => Boolean(u.isFeatured))
      .sort((a, b) => {
        const prioA = typeof a.featuredPriority === 'number' ? a.featuredPriority : 99;
        const prioB = typeof b.featuredPriority === 'number' ? b.featuredPriority : 99;
        if (prioA !== prioB) return prioA - prioB;
        const timeA = a.featuredAt ? Date.parse(a.featuredAt) || 0 : 0;
        const timeB = b.featuredAt ? Date.parse(b.featuredAt) || 0 : 0;
        if (timeA !== timeB) return timeB - timeA;
        return String(a.name || '').localeCompare(String(b.name || ''));
      });
    return pinnedFeatured.length > 0 ? pinnedFeatured : published.slice(0, 6);
  }, [universities]);
  const featuredCount = useMemo(
    () => universities.filter((u) => (!u.publishStatus || u.publishStatus === 'published') && Boolean(u.isFeatured)).length,
    [universities]
  );
  const total = featuredUniversities.length;
  const maxIndex = Math.max(0, total - itemsPerView);

  // Clamp index if itemsPerView or universities count changes
  useEffect(() => {
    if (currentIndex > maxIndex) {
      setCurrentIndex(maxIndex);
    }
  }, [maxIndex, currentIndex]);

  // Auto-sliding every 5 seconds without layout shift
  useEffect(() => {
    if (!isPlaying || total <= itemsPerView || editingUniversity !== undefined) return;
    const interval = setInterval(() => {
      setCurrentIndex((prev) => (prev >= maxIndex ? 0 : prev + 1));
    }, 5000);
    return () => clearInterval(interval);
  }, [isPlaying, total, maxIndex, itemsPerView, editingUniversity]);

  const handleNext = () => {
    setCurrentIndex((prev) => (prev >= maxIndex ? 0 : prev + 1));
  };

  const handlePrev = () => {
    setCurrentIndex((prev) => (prev <= 0 ? maxIndex : prev - 1));
  };

  // Touch swipe support
  const handleTouchStart = (e: React.TouchEvent) => {
    touchStartX.current = e.targetTouches[0].clientX;
  };

  const handleTouchMove = (e: React.TouchEvent) => {
    touchEndX.current = e.targetTouches[0].clientX;
  };

  const handleTouchEnd = () => {
    if (!touchStartX.current || !touchEndX.current) return;
    const diff = touchStartX.current - touchEndX.current;
    if (diff > 40) handleNext();
    if (diff < -40) handlePrev();
    touchStartX.current = null;
    touchEndX.current = null;
  };

  if (!universities || universities.length === 0) return null;

  return (
    <section 
      data-testid="featured-university-discovery-section"
      className="py-4 sm:py-6 bg-transparent border-y border-white/65 overflow-hidden w-full max-w-[100vw]"
      onMouseEnter={() => setIsPlaying(false)}
      onMouseLeave={() => setIsPlaying(true)}
      aria-label="University Discovery Carousel"
    >
      <div className="max-w-7xl mx-auto px-3 sm:px-6 lg:px-8 space-y-3.5">
        
        {/* Header with Title & Navigation Controls */}
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2.5 sm:gap-4">
          <div className="space-y-0.5 min-w-0">
            <div className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[10px] sm:text-[11px] font-bold bg-blue-100 text-blue-900">
              <Sparkles className="w-3 h-3 text-blue-600" />
              <span>
                {featuredCount > 0
                  ? `Accredited Global Campuses · ${featuredCount} Featured`
                  : 'Accredited Global Campuses'}
              </span>
            </div>
            <h2 className="text-base sm:text-2xl font-extrabold text-[#0B2545] font-display">
              Featured University Discovery
            </h2>
            <p className="text-[11px] sm:text-xs text-slate-500">
              Explore featured global campuses welcoming Nepali students with verified scholarships, on-campus support, and strong career outcomes.
            </p>
          </div>

          {/* Controls: Admin Add + Play/Pause + Arrow Buttons */}
          <div className="flex items-center gap-2 self-end sm:self-auto shrink-0">
            {isAdmin && (
              <button
                type="button"
                onClick={() => setEditingUniversity(null)}
                className="px-3 py-1.5 rounded-full bg-orange-600 hover:bg-orange-700 text-white text-xs font-bold flex items-center gap-1 shadow-2xs cursor-pointer transition-colors"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>Add Uni</span>
              </button>
            )}

            <button
              type="button"
              onClick={() => setIsPlaying(!isPlaying)}
              className="px-2.5 py-1.5 rounded-full bg-slate-100 hover:bg-slate-200 text-slate-600 text-[11px] font-semibold flex items-center gap-1 cursor-pointer transition-colors"
              title={isPlaying ? 'Pause carousel auto-slide' : 'Resume carousel auto-slide'}
            >
              {isPlaying ? <Pause className="w-3 h-3 text-orange-500" /> : <Play className="w-3 h-3 text-emerald-600" />}
              <span>{isPlaying ? 'Auto' : 'Paused'}</span>
            </button>

            <div className="inline-flex items-center bg-white border border-slate-200 rounded-full p-0.5 shadow-2xs">
              <button
                type="button"
                onClick={handlePrev}
                className="w-8 h-8 rounded-full hover:bg-slate-100 text-slate-700 flex items-center justify-center transition-all cursor-pointer active:scale-95"
                aria-label="Previous university"
              >
                <ChevronLeft className="w-4 h-4" />
              </button>
              <span className="w-px h-4 bg-slate-200" />
              <button
                type="button"
                onClick={handleNext}
                className="w-8 h-8 rounded-full hover:bg-slate-100 text-slate-700 flex items-center justify-center transition-all cursor-pointer active:scale-95"
                aria-label="Next university"
              >
                <ChevronRight className="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>

        {/* Carousel Viewport with Locked Height, Fixed Aspect Ratio & Smooth CSS Transform (Zero Jitter) */}
        <div 
          className="relative overflow-hidden w-full h-[468px] sm:h-[484px] select-none"
          onTouchStart={handleTouchStart}
          onTouchMove={handleTouchMove}
          onTouchEnd={handleTouchEnd}
        >
          <div 
            className="flex h-full transition-transform duration-500 ease-out will-change-transform"
            style={{
              transform: `translateX(-${currentIndex * (100 / itemsPerView)}%)`
            }}
          >
            {featuredUniversities.map((uni) => {
              const isSaved = savedUniversities.includes(uni.id);
              const isCompared = compareList.includes(uni.id);
              const isIndia = isIndiaCountry(uni);
              const countryMeta = getCountryByCode(resolveUniversityCountryCode(uni));
              const intlRankBadge = !isIndia ? formatRankingBadge(uni) : null;
              const intlFeeDisplay = !isIndia ? formatYearlyFeeDisplayUSD(uni) : null;
              const locationParts = isIndia
                ? [uni.city, uni.state].filter(Boolean)
                : [uni.city, uni.state, countryMeta.name].filter(Boolean);
              const safeCourses = Array.isArray(uni.courses) ? uni.courses : [];
              const domesticPkg = uni.placementStats?.highestDomesticPackageLPA || uni.placementStats?.highestPackageLPA;
              const intlPkgText =
                uni.placementStats?.highestInternationalPackageText?.split('(')[0]?.trim() ||
                (uni.placementStats?.highestInternationalPackageLPA ? `₹${uni.placementStats.highestInternationalPackageLPA} LPA` : '₹1.02 Cr');

              return (
                <div
                  key={uni.id}
                  data-testid={`featured-carousel-card-${uni.id}`}
                  style={{ width: `${100 / itemsPerView}%` }}
                  className="shrink-0 h-full px-1.5 sm:px-2.5 box-border"
                >
                  <div className="glass-card h-full w-full rounded-2xl sm:rounded-3xl hover:bg-white/75 transition-all duration-300 flex flex-col justify-between overflow-hidden group relative">
                    {/* Admin CMS Edit/Delete Overlay */}
                    {isAdmin && (
                      <div className="absolute top-2.5 right-2.5 z-20 flex items-center gap-1">
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setEditingUniversity(uni);
                          }}
                          className="p-1.5 rounded-lg bg-white/95 hover:bg-blue-50 text-blue-700 shadow-md border border-slate-200 cursor-pointer"
                          title="Edit University"
                        >
                          <Pencil className="w-3.5 h-3.5" />
                        </button>
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            deleteUniversity(uni.id);
                          }}
                          className="p-1.5 rounded-lg bg-white/95 hover:bg-rose-50 text-rose-600 shadow-md border border-slate-200 cursor-pointer"
                          title="Delete University"
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    )}

                    {/* Top Image Banner with Fixed Aspect Ratio */}
                    <div className="relative h-36 sm:h-40 w-full shrink-0 overflow-hidden bg-slate-900">
                      <img
                        src={
                          optimizeImageUrl(uni.bannerUrl, { width: 640, quality: 75, format: 'webp' }) ||
                          'https://images.unsplash.com/photo-1541339907198-e08756dedf3f?w=640&auto=format&fit=crop&fm=webp&q=75'
                        }
                        alt={`${uni.name} campus view`}
                        className="w-full h-full object-cover opacity-90"
                        loading="lazy"
                        decoding="async"
                        onError={(e) => {
                          (e.target as HTMLImageElement).src =
                            'https://images.unsplash.com/photo-1541339907198-e08756dedf3f?w=640&auto=format&fit=crop&fm=webp&q=75';
                        }}
                      />
                      <div className="absolute inset-0 bg-gradient-to-t from-black/85 via-black/25 to-transparent" />

                      {/* Logo & Accreditation / Country Badge */}
                      <div className="absolute top-2.5 left-2.5 flex items-center gap-2">
                        <UniversityLogo
                          university={uni}
                          size="sm"
                          className="border-white/40 shadow-md"
                        />
                        {isIndia ? (
                          <div className="bg-black/70 backdrop-blur-md px-2 py-0.5 rounded-lg border border-white/20 text-white text-[10px] font-bold">
                            NAAC {uni.naacGrade}
                          </div>
                        ) : (
                          <div className="bg-white/95 backdrop-blur-md px-2 py-0.5 rounded-lg border border-white/40 text-[#0B2545] text-[10px] font-bold flex items-center gap-1 shadow-xs">
                            <CountryFlag country={countryMeta.code} size="xs" />
                            <span>{countryMeta.name}</span>
                          </div>
                        )}
                      </div>

                      {/* Placement / Ranking Highlight */}
                      {!isAdmin && isIndia && uni.placementStats?.highestInternationalPackageText && (
                        <div className="absolute top-2.5 right-2.5 bg-gradient-to-r from-amber-500 to-orange-500 text-white text-[9.5px] font-black px-2 py-0.5 rounded-lg shadow-md uppercase tracking-wider">
                          {uni.placementStats.highestInternationalPackageText.split('(')[0]}
                        </div>
                      )}
                      {!isAdmin && !isIndia && intlRankBadge && (
                        <div className="absolute top-2.5 right-2.5 bg-gradient-to-r from-amber-500 to-orange-500 text-white text-[9.5px] font-black px-2 py-0.5 rounded-lg shadow-md uppercase tracking-wider">
                          {intlRankBadge}
                        </div>
                      )}

                      {/* City & University Title */}
                      <div className="absolute bottom-2.5 left-2.5 right-2.5 text-white">
                        <div className="flex items-center gap-1.5 text-[11px] text-slate-200">
                          <MapPin className="w-3 h-3 text-orange-400 shrink-0" />
                          <span className="truncate">{locationParts.join(', ')}</span>
                          {uni.established ? (
                            <>
                              <span>•</span>
                              <span className="shrink-0">Est. {uni.established}</span>
                            </>
                          ) : null}
                        </div>
                        <h3 className="text-sm sm:text-base font-bold text-white truncate drop-shadow-sm mt-0.5">
                          {uni.name}
                        </h3>
                      </div>
                    </div>

                    {/* Card Body */}
                    <div className="p-3.5 sm:p-4 flex-1 flex flex-col justify-between space-y-2 overflow-hidden">
                      <div className="space-y-2">
                        {/* 2-Column Metric Grid (Country-Aware) */}
                        {isIndia ? (
                          <div className="grid grid-cols-2 gap-2 p-2 rounded-xl bg-slate-50 border border-slate-200/80 text-[11px]">
                            <div>
                              <span className="text-[9px] text-slate-500 uppercase block font-semibold">🇮🇳 Domestic</span>
                              <span className="font-extrabold text-[#0B2545] text-xs">
                                {domesticPkg ? `₹${domesticPkg} LPA` : 'Verified'}
                              </span>
                            </div>
                            <div className="border-l border-slate-200 pl-2">
                              <span className="text-[9px] text-emerald-700 uppercase block font-bold">🌍 Global Offer</span>
                              <span className="font-extrabold text-[#008764] text-xs bg-emerald-100/70 px-1 py-0.2 rounded inline-block truncate max-w-full">
                                {intlPkgText}
                              </span>
                            </div>
                          </div>
                        ) : (
                          <div className="grid grid-cols-2 gap-2 p-2 rounded-xl bg-slate-50 border border-slate-200/80 text-[11px]">
                            <div>
                              <span className="text-[9px] text-slate-500 uppercase block font-semibold">🌍 Global Rank</span>
                              <span className="font-extrabold text-[#0B2545] text-xs truncate block">
                                {intlRankBadge || 'QS Ranked'}
                              </span>
                            </div>
                            <div className="border-l border-slate-200 pl-2">
                              <span className="text-[9px] text-emerald-700 uppercase block font-bold">Est. Tuition</span>
                              <span className="font-extrabold text-[#008764] text-xs bg-emerald-100/70 px-1 py-0.2 rounded inline-block truncate max-w-full">
                                {intlFeeDisplay || `${uni.scholarshipsAvailable?.length || 0}+ Grants`}
                              </span>
                            </div>
                          </div>
                        )}

                        {/* Community / Intake Indicator */}
                        {isIndia ? (
                          <div className="p-1.5 rounded-xl bg-blue-50/70 border border-blue-100 text-[11px] flex items-center justify-between text-slate-700">
                            <span className="flex items-center gap-1 font-semibold text-blue-950 truncate">
                              <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                              <span>{uni.nepalSupport?.nepaliStudentCount || 50}+ Nepali Students</span>
                            </span>
                            <span className="text-[9px] font-bold text-[#008764] bg-emerald-50 px-1.5 py-0.5 rounded shrink-0">TU OK</span>
                          </div>
                        ) : (
                          <div className="p-1.5 rounded-xl bg-blue-50/70 border border-blue-100 text-[11px] flex items-center justify-between text-slate-700 gap-2">
                            <span className="flex items-center gap-1 font-semibold text-blue-950 truncate">
                              <CountryFlag country={countryMeta.code} size="xs" />
                              <span className="truncate">{uni.intakeMonths || countryMeta.intakeText}</span>
                            </span>
                            <span className="text-[9px] font-bold text-[#008764] bg-emerald-50 px-1.5 py-0.5 rounded shrink-0">Open</span>
                          </div>
                        )}

                        {/* Popular Courses */}
                        <div className="flex flex-wrap gap-1 overflow-hidden max-h-6">
                          {safeCourses.slice(0, 3).map((c) => (
                            <span key={c.id} className="text-[9.5px] font-semibold px-1.5 py-0.5 rounded-md bg-slate-100 text-slate-700 truncate max-w-[120px]">
                              {isIndia ? (c.degree || c.name) : (c.name || c.degree)}
                            </span>
                          ))}
                        </div>
                      </div>

                      {/* Action Buttons */}
                      <div className="pt-2 border-t border-slate-100 space-y-1.5 shrink-0">
                        <div className="grid grid-cols-2 gap-1.5">
                          <button
                            type="button"
                            onClick={() => setSelectedUniForModal(uni)}
                            className="w-full py-1.5 px-2 rounded-xl border border-slate-200 hover:border-slate-300 text-slate-800 text-xs font-bold transition-colors text-center cursor-pointer"
                          >
                            Details
                          </button>

                          <button
                            type="button"
                            onClick={() => addToCompare(uni.id)}
                            className={`w-full py-1.5 px-2 rounded-xl border text-xs font-bold transition-colors text-center cursor-pointer flex items-center justify-center gap-1 ${
                              isCompared
                                ? 'bg-indigo-50 border-indigo-300 text-indigo-700'
                                : 'border-slate-200 hover:border-slate-300 text-slate-700'
                            }`}
                          >
                            <Layers className="w-3 h-3" />
                            <span>{isCompared ? 'Comparing' : 'Compare'}</span>
                          </button>
                        </div>

                        <div className="grid grid-cols-4 gap-1.5">
                          <button
                            type="button"
                            onClick={() => toggleSaveUniversity(uni.id)}
                            className={`col-span-1 py-1.5 rounded-xl border text-xs font-bold flex items-center justify-center transition-colors cursor-pointer ${
                              isSaved 
                                ? 'bg-rose-50 border-rose-300 text-rose-600'
                                : 'border-slate-200 hover:bg-slate-50 text-slate-500'
                            }`}
                            title={isSaved ? 'Saved' : 'Save'}
                          >
                            <Bookmark className={`w-3.5 h-3.5 ${isSaved ? 'fill-current' : ''}`} />
                          </button>

                          <button
                            type="button"
                            onClick={() => startAdmissionInquiry(uni, safeCourses[0])}
                            className="col-span-3 py-1.5 px-2 rounded-xl bg-[#F97316] hover:bg-[#EA580C] text-white text-xs font-bold transition-all flex items-center justify-center gap-1 shadow-xs cursor-pointer active:scale-95"
                          >
                            <span>Apply Now</span>
                            <ArrowRight className="w-3 h-3" />
                          </button>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>

        {/* View All Universities Button */}
        <div className="text-center pt-1">
          <button
            type="button"
            onClick={() => {
              setActiveTab('universities');
              window.scrollTo({ top: 0, behavior: 'smooth' });
            }}
            className="inline-flex items-center gap-2 px-5 py-2 rounded-full bg-white border border-slate-300 hover:border-slate-400 text-slate-800 font-bold text-xs shadow-2xs transition-all cursor-pointer"
          >
            <span>Explore All {universities.length}+ Global Universities</span>
            <ArrowRight className="w-3.5 h-3.5 text-orange-500" />
          </button>
        </div>

      </div>

      {/* Admin CMS University Add / Edit Modal */}
      {editingUniversity !== undefined && (
        <Suspense fallback={null}>
          <UniversityEditModal
            isOpen={true}
            onClose={() => setEditingUniversity(undefined)}
            university={editingUniversity || null}
            onSave={(saved) => {
              if (editingUniversity) {
                updateUniversity(saved);
              } else {
                addUniversity(saved);
              }
              setEditingUniversity(undefined);
            }}
            onDelete={(id) => {
              deleteUniversity(id);
              setEditingUniversity(undefined);
            }}
          />
        </Suspense>
      )}
    </section>
  );
};
