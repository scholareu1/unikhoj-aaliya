import React, { useEffect, useRef, useState } from 'react';
import { 
  ArrowRight, 
  Star, 
  ChevronRight,
  MessageCircle,
  Phone,
  Mail,
  Pencil,
  RotateCcw,
  CheckCircle2,
  X,
  Volume2,
  VolumeX
} from 'lucide-react';
import { useUniKhoj } from '../context/UniKhojContext.tsx';
import type { StudentStoryItem } from '../types/index.ts';
import { 
  getNewStudentWhatsAppUrl, 
  cleanPhoneDigits,
  DEFAULT_NEW_STUDENT_PHONE,
  DEFAULT_EXISTING_STUDENT_PHONE,
  DEFAULT_OFFICIAL_EMAIL
} from '../config/business.ts';
import { SocialLinksRow } from './SocialLinksRow.tsx';

export const HowItWorksSection: React.FC = () => {
  const { setActiveTab } = useUniKhoj();

  const steps = [
    {
      num: '01',
      title: 'Discover & Smart Match',
      desc: 'Browse verified Global universities or use UniMatch to analyze your Class 12 NEB percentage and annual budget.',
      badge: 'Step 1'
    },
    {
      num: '02',
      title: 'Compare & Connect with Seniors',
      desc: 'Evaluate side-by-side fee matrices and chat with verified Nepali seniors studying at the campus regarding hostel food, life, and teachers.',
      badge: 'Step 2'
    },
    {
      num: '03',
      title: 'Get Free Admission & Visa Guidance',
      desc: 'Submit your pre-admission inquiry with your document checklist. Receive counselor support for provisional offers and TU equivalence.',
      badge: 'Step 3'
    }
  ];

  return (
    <section className="py-6 sm:py-10 bg-white border-y border-slate-200">
      <div className="max-w-7xl mx-auto px-3 sm:px-6 lg:px-8 space-y-5 sm:space-y-8">
        <div className="text-center max-w-2xl mx-auto space-y-1.5">
          <span className="px-2.5 py-0.5 rounded-full text-[10px] sm:text-xs font-bold bg-blue-50 text-blue-800 border border-blue-200 uppercase tracking-wider">
            Clear, Transparent Process
          </span>
          <h2 className="text-lg sm:text-2xl font-extrabold text-[#0B2545] font-display">
            How UniKhoj Works in Three Simple Steps
          </h2>
          <p className="text-[11px] sm:text-sm text-slate-600">
            From your hometown in Nepal to your first day in a Global university lecture hall—we walk beside you every step of the way.
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-3.5 sm:gap-5">
          {steps.map((st) => (
            <div 
              key={st.num}
              className="p-4 sm:p-5 rounded-2xl bg-slate-50 border border-slate-200 hover:border-orange-300 transition-all space-y-2 sm:space-y-3 relative group"
            >
              <div className="flex items-center justify-between">
                <span className="text-2xl font-extrabold font-display text-orange-500">
                  {st.num}
                </span>
                <span className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-white text-slate-700 border border-slate-200">
                  {st.badge}
                </span>
              </div>

              <h3 className="text-sm sm:text-base font-bold text-slate-900 group-hover:text-blue-900 transition-colors">
                {st.title}
              </h3>

              <p className="text-[11px] sm:text-xs text-slate-600 leading-relaxed">
                {st.desc}
              </p>
            </div>
          ))}
        </div>

        <div className="text-center pt-1">
          <button
            type="button"
            onClick={() => setActiveTab('unimatch')}
            className="px-5 py-2 sm:px-6 sm:py-2.5 rounded-xl bg-[#0B2545] hover:bg-[#1E3A8A] text-white text-xs sm:text-sm font-bold shadow-md inline-flex items-center gap-1.5 transition-all cursor-pointer"
          >
            <span>Start with UniMatch Smart Finder</span>
            <ArrowRight className="w-3.5 h-3.5 text-orange-400" />
          </button>
        </div>
      </div>
    </section>
  );
};

export const PopularCoursesSection: React.FC<{ onSelectCourse: (stream: string) => void }> = ({ onSelectCourse }) => {
  const { setActiveTab } = useUniKhoj();

  const courses = [
    { name: 'B.Tech in Computer Science & AI', count: '14+ Universities', stream: 'Engineering & Tech', icon: '💻' },
    { name: 'B.Sc Nursing (INC Approved)', count: '9+ Universities', stream: 'Medicine & Health', icon: '🩺' },
    { name: 'Bachelor of Business Administration (BBA)', count: '18+ Universities', stream: 'Management', icon: '📈' },
    { name: 'Bachelor of Computer Applications (BCA)', count: '12+ Universities', stream: 'Engineering & Tech', icon: '⚡' },
    { name: 'Bachelor of Pharmacy (B.Pharm)', count: '8+ Universities', stream: 'Medicine & Health', icon: '💊' },
    { name: 'B.A. LL.B. (5-Year Integrated Law)', count: '6+ Universities', stream: 'Law & Humanities', icon: '⚖️' }
  ];

  return (
    <section className="py-5 sm:py-9 bg-slate-50">
      <div className="max-w-7xl mx-auto px-3 sm:px-6 lg:px-8 space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-2">
          <div>
            <span className="text-[10px] sm:text-xs font-bold text-orange-600 uppercase tracking-wider">
              Trending for 2027 Admissions
            </span>
            <h2 className="text-base sm:text-2xl font-extrabold text-[#0B2545] font-display mt-0.5">
              Popular Programs for Nepali Students
            </h2>
          </div>

          <button
            type="button"
            onClick={() => setActiveTab('universities')}
            className="text-[11px] sm:text-xs font-bold text-blue-700 hover:text-blue-900 flex items-center gap-1 self-start sm:self-auto cursor-pointer"
          >
            <span>View All Degrees</span>
            <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>

        <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-2 sm:gap-3">
          {courses.map((item, idx) => (
            <button
              key={idx}
              type="button"
              onClick={() => {
                onSelectCourse(item.stream);
                setActiveTab('universities');
              }}
              className="p-3.5 rounded-2xl bg-white border border-slate-200 hover:border-orange-400 hover:shadow-md transition-all text-left flex flex-col justify-between space-y-2.5 group cursor-pointer"
            >
              <span className="text-xl">{item.icon}</span>
              <div>
                <h3 className="font-bold text-slate-900 text-xs leading-snug group-hover:text-orange-600 transition-colors">
                  {item.name}
                </h3>
                <span className="text-[10px] text-slate-500 block mt-1">
                  {item.count}
                </span>
              </div>
            </button>
          ))}
        </div>
      </div>
    </section>
  );
};

export const AboutAndSupportSection: React.FC = () => {
  const { isAdmin, whatsappConfig, updateWhatsappConfig, resetWhatsappConfig } = useUniKhoj();
  const [isEditingNumbers, setIsEditingNumbers] = useState(false);
  const [newStudentInput, setNewStudentInput] = useState(whatsappConfig.newStudentPhone);
  const [existingStudentInput, setExistingStudentInput] = useState(whatsappConfig.existingStudentPhone);
  const [emailInput, setEmailInput] = useState(whatsappConfig.officialEmail);

  const openEditor = () => {
    setNewStudentInput(whatsappConfig.newStudentPhone);
    setExistingStudentInput(whatsappConfig.existingStudentPhone);
    setEmailInput(whatsappConfig.officialEmail);
    setIsEditingNumbers(true);
  };

  const handleSaveNumbers = (e: React.FormEvent) => {
    e.preventDefault();
    updateWhatsappConfig({
      newStudentPhone: newStudentInput,
      existingStudentPhone: existingStudentInput,
      officialEmail: emailInput
    });
    setIsEditingNumbers(false);
  };

  const newStudentWaUrl = getNewStudentWhatsAppUrl(whatsappConfig.newStudentPhone);
  const directTelUrl = `tel:+${cleanPhoneDigits(whatsappConfig.existingStudentPhone, '9779805007407')}`;

  const highlights = [
    {
      title: 'Verified University Info',
      desc: 'Explore reliable global and Indian universities with transparent tuition, hostel, and course details.'
    },
    {
      title: 'Direct Student Insights',
      desc: 'Hear directly from real students on campus about hostels, academics, and settling into a new city.'
    },
    {
      title: 'Transparent Scholarship Discovery',
      desc: 'Find genuine government, embassy (COMPEX, ICCR), and merit scholarships with clear eligibility.'
    },
    {
      title: 'Smart Admission Tracking',
      desc: 'Track every step of your admission journey, documents, and deadlines together in one place.'
    }
  ];

  return (
    <section
      id="about-student-support"
      data-testid="home-about-section"
      className="py-8 sm:py-10 bg-white border-t border-slate-200"
    >
      <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 space-y-6">
        {/* Compact Header */}
        <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-3">
          <div className="space-y-1.5 max-w-2xl">
            <span className="text-[11px] font-semibold uppercase tracking-wider text-emerald-700">
              About UniKhoj
            </span>
            <h2 className="text-lg sm:text-xl font-bold text-[#0B2545] tracking-tight">
              Your Trusted Guide to Global Education &amp; Scholarships
            </h2>
            <p className="text-sm text-slate-600 leading-relaxed">
              UniKhoj helps Nepali students discover reliable global and Indian universities, compare courses and transparent fee structures, find genuine scholarships, connect with real students on campus, and track every step of their admission journey in one place.
            </p>
          </div>

          {isAdmin && (
            <div className="flex items-center gap-2 shrink-0">
              <button
                type="button"
                onClick={openEditor}
                className="px-3 py-1.5 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-800 border border-slate-200 text-xs font-semibold flex items-center gap-1.5 cursor-pointer"
              >
                <Pencil className="w-3.5 h-3.5 text-slate-600" />
                <span>Edit Contacts</span>
              </button>
              <button
                type="button"
                onClick={resetWhatsappConfig}
                className="px-2.5 py-1.5 rounded-lg bg-white hover:bg-rose-50 text-slate-600 hover:text-rose-700 border border-slate-200 text-xs font-semibold flex items-center gap-1 cursor-pointer"
                title="Reset contact details to default"
              >
                <RotateCcw className="w-3.5 h-3.5" />
                <span>Reset</span>
              </button>
            </div>
          )}
        </div>

        {/* Admin Inline Editor */}
        {isAdmin && isEditingNumbers && (
          <form onSubmit={handleSaveNumbers} className="p-4 rounded-xl bg-slate-50 border border-slate-200 space-y-3">
            <div className="flex items-center justify-between">
              <span className="text-xs font-semibold text-slate-900">
                Edit Official Contact Details
              </span>
              <button
                type="button"
                onClick={() => setIsEditingNumbers(false)}
                className="p-1 rounded-lg text-slate-500 hover:bg-white cursor-pointer"
                aria-label="Close contact editor"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 text-xs">
              <div>
                <label className="block font-medium text-slate-700 mb-1">Admission WhatsApp *</label>
                <input
                  type="text"
                  required
                  value={newStudentInput}
                  onChange={(e) => setNewStudentInput(e.target.value)}
                  placeholder={DEFAULT_NEW_STUDENT_PHONE}
                  className="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs"
                />
              </div>
              <div>
                <label className="block font-medium text-slate-700 mb-1">Support Phone *</label>
                <input
                  type="text"
                  required
                  value={existingStudentInput}
                  onChange={(e) => setExistingStudentInput(e.target.value)}
                  placeholder={DEFAULT_EXISTING_STUDENT_PHONE}
                  className="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs"
                />
              </div>
              <div>
                <label className="block font-medium text-slate-700 mb-1">Official Email *</label>
                <input
                  type="email"
                  required
                  value={emailInput}
                  onChange={(e) => setEmailInput(e.target.value)}
                  placeholder={DEFAULT_OFFICIAL_EMAIL}
                  className="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setIsEditingNumbers(false)}
                className="px-3 py-1.5 rounded-lg bg-white border border-slate-200 text-xs font-medium text-slate-600 cursor-pointer"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-1.5 rounded-lg bg-[#0B2545] hover:bg-[#1E3A8A] text-white text-xs font-semibold flex items-center gap-1.5 cursor-pointer"
              >
                <CheckCircle2 className="w-3.5 h-3.5" />
                <span>Save</span>
              </button>
            </div>
          </form>
        )}

        {/* 4 Concrete Highlights — clean hairline grid, no nested heavy cards */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-x-6 gap-y-4 pt-5 border-t border-slate-200">
          {highlights.map((item) => (
            <div key={item.title} className="space-y-1">
              <h3 className="text-xs font-semibold text-[#0B2545]">
                {item.title}
              </h3>
              <p className="text-xs text-slate-500 leading-relaxed">
                {item.desc}
              </p>
            </div>
          ))}
        </div>

        {/* Direct Contact Strip + Official 6 Social Logos */}
        <div className="pt-5 border-t border-slate-200 flex flex-col lg:flex-row lg:items-center justify-between gap-4">
          <div className="flex flex-wrap items-center gap-x-6 gap-y-2.5 text-xs">
            <a
              href={`mailto:${whatsappConfig.officialEmail}`}
              data-testid="home-about-email-link"
              className="inline-flex items-center gap-2 text-slate-800 hover:text-[#00A896] font-medium transition-colors no-underline"
            >
              <Mail className="w-4 h-4 text-slate-400 shrink-0" />
              <span>{whatsappConfig.officialEmail}</span>
            </a>

            <a
              href={newStudentWaUrl}
              target="_blank"
              rel="noopener noreferrer"
              data-testid="home-about-whatsapp-link"
              className="inline-flex items-center gap-2 text-slate-800 hover:text-[#16a34a] font-medium transition-colors no-underline"
            >
              <MessageCircle className="w-4 h-4 text-[#16a34a] shrink-0" />
              <span>WhatsApp: {whatsappConfig.newStudentPhone}</span>
            </a>

            <a
              href={directTelUrl}
              className="inline-flex items-center gap-1.5 text-slate-600 hover:text-[#0B2545] font-medium transition-colors no-underline"
            >
              <Phone className="w-3.5 h-3.5 text-slate-400 shrink-0" />
              <span>Call</span>
            </a>

            <span className="text-slate-400">Birgunj, Nepal</span>
          </div>

          <SocialLinksRow variant="light" label="UniKhoj official social profiles" />
        </div>
      </div>
    </section>
  );
};

interface StudentStoryCardProps {
  story: StudentStoryItem;
  isUnmuted: boolean;
  onToggleMute: (id: string) => void;
}

const StudentStoryCard: React.FC<StudentStoryCardProps> = ({
  story,
  isUnmuted,
  onToggleMute
}) => {
  const cardRef = useRef<HTMLDivElement | null>(null);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const [videoFailed, setVideoFailed] = useState(false);

  const hasVideo = Boolean(story.videoUrl) && !videoFailed && (story.displayMode === 'video' || story.displayMode === 'both');
  const showText = story.displayMode === 'text' || story.displayMode === 'both' || !hasVideo;

  useEffect(() => {
    setVideoFailed(false);
  }, [story.videoUrl]);

  // Keep muted state strictly synchronized with single-active audio controller
  useEffect(() => {
    const videoEl = videoRef.current;
    if (!videoEl) return;
    videoEl.muted = !isUnmuted;
    if (isUnmuted && videoEl.paused) {
      videoEl.play().catch(() => {
        // Ignore browser autoplay rejections on unmuted playback
      });
    }
  }, [isUnmuted]);

  // Muted autoplay when card enters viewport, auto-pause when scrolled out
  useEffect(() => {
    if (!hasVideo) return;
    const node = cardRef.current;
    const videoEl = videoRef.current;
    if (!node || !videoEl || typeof IntersectionObserver === 'undefined') return;

    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting && entry.intersectionRatio >= 0.45) {
            videoEl.muted = !isUnmuted;
            videoEl.play().catch(() => {
              // Silent fallback when headless/low-power browsers block autoplay
            });
          } else if (!videoEl.paused) {
            videoEl.pause();
          }
        });
      },
      { threshold: [0, 0.45, 0.75] }
    );

    observer.observe(node);
    return () => {
      observer.disconnect();
    };
  }, [hasVideo, isUnmuted]);

  const initials = (story.studentName || 'ST')
    .split(/\s+/)
    .map((p) => p[0])
    .join('')
    .slice(0, 2)
    .toUpperCase();

  return (
    <article
      ref={cardRef}
      data-testid={`student-story-card-${story.id}`}
      className="snap-start shrink-0 w-[85vw] sm:w-[340px] lg:w-[calc((100%-2.5rem)/3)] p-5 rounded-3xl bg-slate-50/70 border border-slate-200 flex flex-col justify-between space-y-4 overflow-hidden"
    >
      <div className="space-y-3">
        {hasVideo && (
          <div className="relative rounded-2xl overflow-hidden bg-slate-900 aspect-[16/10] border border-slate-200/80">
            <video
              ref={videoRef}
              src={story.videoUrl}
              muted={!isUnmuted}
              playsInline
              loop
              preload="metadata"
              onError={() => setVideoFailed(true)}
              className="w-full h-full object-cover"
            />
            <button
              type="button"
              data-testid={`student-story-mute-toggle-${story.id}`}
              onClick={() => onToggleMute(story.id)}
              aria-label={isUnmuted ? `Mute ${story.studentName}'s video review` : `Unmute ${story.studentName}'s video review`}
              aria-pressed={isUnmuted}
              className="absolute bottom-2.5 right-2.5 inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-full bg-slate-950/75 hover:bg-slate-950/90 text-white text-[11px] font-semibold backdrop-blur-sm border border-white/20 shadow-sm cursor-pointer transition-colors"
            >
              {isUnmuted ? (
                <>
                  <Volume2 className="w-3.5 h-3.5 text-emerald-400" />
                  <span>Sound On</span>
                </>
              ) : (
                <>
                  <VolumeX className="w-3.5 h-3.5 text-slate-200" />
                  <span>Tap to Unmute</span>
                </>
              )}
            </button>
          </div>
        )}

        {showText && (
          <div className="space-y-2.5">
            <div className="flex items-center justify-between gap-2">
              <div className="flex text-amber-400 gap-0.5">
                {Array.from({ length: Math.min(5, Math.max(1, story.rating || 5)) }).map((_, i) => (
                  <Star key={i} className="w-4 h-4 fill-current" />
                ))}
              </div>
              {story.reviewDate && (
                <span className="text-[10px] font-semibold text-slate-500 bg-white px-2 py-0.5 rounded-full border border-slate-200">
                  {story.reviewDate}
                </span>
              )}
            </div>
            {story.quote && (
              <p className="text-xs sm:text-sm text-slate-700 italic leading-relaxed">
                &ldquo;{story.quote}&rdquo;
              </p>
            )}
          </div>
        )}
      </div>

      <div className="pt-3 border-t border-slate-200/80 flex items-center gap-3">
        {story.avatarUrl ? (
          <img
            src={story.avatarUrl}
            alt={story.studentName}
            loading="lazy"
            decoding="async"
            className="w-10 h-10 rounded-full object-cover border border-slate-300 shrink-0"
          />
        ) : (
          <div className="w-10 h-10 rounded-full bg-[#0B2545] text-white text-xs font-bold flex items-center justify-center shrink-0">
            {initials}
          </div>
        )}
        <div className="min-w-0">
          <h4 className="font-bold text-slate-900 text-xs sm:text-sm truncate">
            {story.studentName}
          </h4>
          {story.fromLocation && (
            <div className="text-[11px] text-orange-600 font-semibold truncate">
              {story.fromLocation}
            </div>
          )}
          <div className="text-[10px] text-slate-500 truncate">
            {story.universityName}
            {story.courseAndYear ? ` — ${story.courseAndYear}` : ''}
          </div>
        </div>
      </div>
    </article>
  );
};

export const TestimonialsSection: React.FC = () => {
  const { studentStories, studentStoriesLoaded } = useUniKhoj();
  const [unmutedStoryId, setUnmutedStoryId] = useState<string | null>(null);

  const visibleStories = studentStories.filter((s) => s && s.isPublished !== false);

  const handleToggleMute = (id: string) => {
    setUnmutedStoryId((prev) => (prev === id ? null : id));
  };

  if (studentStoriesLoaded && visibleStories.length === 0) {
    return null;
  }

  return (
    <section
      data-testid="student-stories-section"
      className="py-10 sm:py-14 bg-white border-t border-slate-200"
    >
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-8">
        <div className="text-center max-w-2xl mx-auto space-y-2">
          <span className="px-3 py-1 rounded-full text-xs font-bold bg-emerald-50 text-emerald-800 border border-emerald-200">
            Student Stories
          </span>
          <h2 className="text-2xl sm:text-3xl font-extrabold text-[#0B2545] font-display">
            Loved by Nepali Students Worldwide
          </h2>
          <p className="text-xs sm:text-sm text-slate-600">
            Read and watch genuine experiences from students who used UniKhoj to compare universities and scholarships for 2027.
          </p>
        </div>

        {!studentStoriesLoaded && visibleStories.length === 0 ? (
          <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
            {[0, 1, 2].map((i) => (
              <div
                key={i}
                className="h-52 rounded-3xl bg-slate-100 border border-slate-200 animate-pulse"
              />
            ))}
          </div>
        ) : (
          <div
            data-testid="student-stories-track"
            className="flex gap-4 md:gap-5 overflow-x-auto snap-x snap-mandatory pb-3 -mx-4 px-4 md:mx-0 md:px-0"
          >
            {visibleStories.map((story) => (
              <StudentStoryCard
                key={story.id}
                story={story}
                isUnmuted={unmutedStoryId === story.id}
                onToggleMute={handleToggleMute}
              />
            ))}
          </div>
        )}
      </div>
    </section>
  );
};

