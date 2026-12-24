import React, { useCallback, useEffect, useState } from 'react';
import {
  MessageSquareQuote,
  Video,
  FileText,
  Plus,
  Trash2,
  Edit3,
  ArrowUp,
  ArrowDown,
  Upload,
  Loader2,
  Check,
  X,
  Eye,
  EyeOff,
  Star
} from 'lucide-react';
import type { StudentStoryDisplayMode, StudentStoryItem } from '../../../types/index.ts';

interface StudentStoriesManagerProps {
  adminToken: string | null;
  onToast: (message: string, type?: 'success' | 'error') => void;
  onStatsChanged?: () => void;
}

function readFileAsBase64(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result || ''));
    reader.onerror = () => reject(new Error('Failed to read selected file.'));
    reader.readAsDataURL(file);
  });
}

export const StudentStoriesManager: React.FC<StudentStoriesManagerProps> = ({
  adminToken,
  onToast,
  onStatsChanged
}) => {
  const [items, setItems] = useState<StudentStoryItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [uploadingField, setUploadingField] = useState<'avatar' | 'video' | null>(null);
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);

  // Form state
  const [editingId, setEditingId] = useState<string | null>(null);
  const [studentName, setStudentName] = useState('');
  const [avatarUrl, setAvatarUrl] = useState('');
  const [universityName, setUniversityName] = useState('');
  const [courseAndYear, setCourseAndYear] = useState('');
  const [fromLocation, setFromLocation] = useState('');
  const [reviewDate, setReviewDate] = useState('2027');
  const [quote, setQuote] = useState('');
  const [videoUrl, setVideoUrl] = useState('');
  const [displayMode, setDisplayMode] = useState<StudentStoryDisplayMode>('text');
  const [rating, setRating] = useState(5);
  const [isPublished, setIsPublished] = useState(true);

  const authHeaders = useCallback((): Record<string, string> => {
    const h: Record<string, string> = {};
    if (adminToken) h['x-admin-token'] = adminToken;
    return h;
  }, [adminToken]);

  const broadcastUpdated = (nextList?: StudentStoryItem[]) => {
    if (typeof window !== 'undefined') {
      window.dispatchEvent(
        new CustomEvent('unikhoj:student-stories-updated', {
          detail: { studentStories: nextList }
        })
      );
    }
  };

  const loadStories = useCallback(async () => {
    setLoading(true);
    try {
      const res = await fetch('/api/admin/student-stories', {
        credentials: 'include',
        cache: 'no-store',
        headers: authHeaders()
      });
      if (res.ok) {
        const data = await res.json().catch(() => null);
        if (Array.isArray(data?.studentStories)) {
          setItems(data.studentStories);
          return;
        }
      }
      // Fallback to public endpoint if admin session is still hydrating
      const pubRes = await fetch('/api/student-stories', { cache: 'no-store' });
      const pubData = await pubRes.json().catch(() => null);
      if (Array.isArray(pubData?.studentStories)) {
        setItems(pubData.studentStories);
      }
    } finally {
      setLoading(false);
    }
  }, [authHeaders]);

  useEffect(() => {
    void loadStories();
  }, [loadStories]);

  const resetForm = () => {
    setEditingId(null);
    setStudentName('');
    setAvatarUrl('');
    setUniversityName('');
    setCourseAndYear('');
    setFromLocation('');
    setReviewDate('2027');
    setQuote('');
    setVideoUrl('');
    setDisplayMode('text');
    setRating(5);
    setIsPublished(true);
  };

  const populateForm = (item: StudentStoryItem) => {
    setEditingId(item.id);
    setStudentName(item.studentName || '');
    setAvatarUrl(item.avatarUrl || '');
    setUniversityName(item.universityName || '');
    setCourseAndYear(item.courseAndYear || '');
    setFromLocation(item.fromLocation || '');
    setReviewDate(item.reviewDate || '2027');
    setQuote(item.quote || '');
    setVideoUrl(item.videoUrl || '');
    setDisplayMode(item.displayMode || (item.videoUrl ? 'both' : 'text'));
    setRating(item.rating || 5);
    setIsPublished(item.isPublished !== false);
  };

  const handleUpload = async (file: File, target: 'avatar' | 'video') => {
    const maxBytes = target === 'video' ? 25 * 1024 * 1024 : 5 * 1024 * 1024;
    if (file.size > maxBytes) {
      onToast(
        target === 'video'
          ? 'Video must be 25 MB or smaller. Alternatively paste a direct HTTPS MP4/WebM URL.'
          : 'Avatar image must be 5 MB or smaller.',
        'error'
      );
      return;
    }
    setUploadingField(target);
    try {
      const dataBase64 = await readFileAsBase64(file);
      const res = await fetch('/api/admin/student-stories/upload', {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json', ...authHeaders() },
        body: JSON.stringify({
          filename: file.name,
          mimeType: file.type,
          dataBase64
        })
      });
      const data = await res.json().catch(() => null);
      if (res.ok && data?.success && data?.url) {
        if (target === 'avatar') {
          setAvatarUrl(data.url);
          onToast('Profile photo uploaded');
        } else {
          setVideoUrl(data.url);
          if (displayMode === 'text') setDisplayMode(quote.trim() ? 'both' : 'video');
          onToast('Student review video uploaded');
        }
      } else {
        onToast(data?.error || 'Upload failed. You can also paste a direct HTTPS URL.', 'error');
      }
    } catch {
      onToast('Upload failed. Please try a smaller file or HTTPS URL.', 'error');
    } finally {
      setUploadingField(null);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!studentName.trim() || !universityName.trim()) {
      onToast('Student name and university name are required', 'error');
      return;
    }
    if (displayMode === 'video' && !videoUrl.trim()) {
      onToast('Please upload a video or enter a video URL for Video mode', 'error');
      return;
    }
    if (displayMode === 'text' && !quote.trim()) {
      onToast('Please enter the student review text', 'error');
      return;
    }
    if (displayMode === 'both' && !videoUrl.trim() && !quote.trim()) {
      onToast('Please provide a video URL and/or review quote', 'error');
      return;
    }

    setSaving(true);
    try {
      const payload = {
        studentName: studentName.trim(),
        avatarUrl: avatarUrl.trim(),
        universityName: universityName.trim(),
        courseAndYear: courseAndYear.trim(),
        fromLocation: fromLocation.trim(),
        reviewDate: reviewDate.trim() || '2027',
        quote: quote.trim(),
        videoUrl: videoUrl.trim(),
        displayMode,
        rating,
        isPublished
      };

      const url = editingId
        ? `/api/admin/student-stories/${encodeURIComponent(editingId)}`
        : '/api/admin/student-stories';
      const res = await fetch(url, {
        method: editingId ? 'PUT' : 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json', ...authHeaders() },
        body: JSON.stringify(payload)
      });
      const data = await res.json().catch(() => null);
      if (res.ok && data?.success) {
        const nextList: StudentStoryItem[] = Array.isArray(data.studentStories)
          ? data.studentStories
          : items;
        setItems(nextList);
        broadcastUpdated(nextList);
        onStatsChanged?.();
        onToast(editingId ? 'Student story updated live' : 'Student story added live');
        resetForm();
      } else {
        onToast(data?.error || 'Failed to save student story', 'error');
      }
    } finally {
      setSaving(false);
    }
  };

  const handleTogglePublished = async (item: StudentStoryItem) => {
    const nextPublished = !item.isPublished;
    const res = await fetch(`/api/admin/student-stories/${encodeURIComponent(item.id)}`, {
      method: 'PUT',
      credentials: 'include',
      headers: { 'Content-Type': 'application/json', ...authHeaders() },
      body: JSON.stringify({ isPublished: nextPublished })
    });
    const data = await res.json().catch(() => null);
    if (res.ok && data?.success && Array.isArray(data.studentStories)) {
      setItems(data.studentStories);
      broadcastUpdated(data.studentStories);
      onToast(nextPublished ? 'Story published to homepage' : 'Story unpublished');
    } else {
      onToast(data?.error || 'Failed to update publish status', 'error');
    }
  };

  const handleDelete = async (id: string) => {
    const res = await fetch(`/api/admin/student-stories/${encodeURIComponent(id)}`, {
      method: 'DELETE',
      credentials: 'include',
      headers: authHeaders()
    });
    const data = await res.json().catch(() => null);
    if (res.ok && data?.success) {
      const nextList: StudentStoryItem[] = Array.isArray(data.studentStories)
        ? data.studentStories
        : items.filter((i) => i.id !== id);
      setItems(nextList);
      setConfirmDeleteId(null);
      if (editingId === id) resetForm();
      broadcastUpdated(nextList);
      onStatsChanged?.();
      onToast('Student story deleted');
    } else {
      onToast(data?.error || 'Failed to delete student story', 'error');
    }
  };

  const handleMove = async (index: number, delta: -1 | 1) => {
    const target = index + delta;
    if (target < 0 || target >= items.length) return;
    const next = [...items];
    const [moved] = next.splice(index, 1);
    next.splice(target, 0, moved);
    setItems(next);
    const res = await fetch('/api/admin/student-stories/reorder', {
      method: 'POST',
      credentials: 'include',
      headers: { 'Content-Type': 'application/json', ...authHeaders() },
      body: JSON.stringify({ orderedIds: next.map((s) => s.id) })
    });
    const data = await res.json().catch(() => null);
    if (res.ok && data?.success && Array.isArray(data.studentStories)) {
      setItems(data.studentStories);
      broadcastUpdated(data.studentStories);
      onToast('Story order updated');
    } else {
      void loadStories();
      onToast('Failed to save new order', 'error');
    }
  };

  const publishedCount = items.filter((i) => i.isPublished !== false).length;

  return (
    <section
      data-testid="admin-student-stories-section"
      className="pt-6 mt-6 border-t border-slate-200 space-y-4"
    >
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
        <div>
          <h3 className="text-sm font-semibold tracking-tight text-slate-900 flex items-center gap-2">
            <MessageSquareQuote className="w-4 h-4 text-emerald-600" />
            <span>Student Stories &amp; Reviews</span>
          </h3>
          <p className="text-xs text-slate-500">
            Manage hybrid video and text student reviews shown in &ldquo;Loved by Nepali Students Worldwide&rdquo;.
            Edits update live immediately.
          </p>
        </div>
        <span className="inline-flex items-center gap-1.5 self-start sm:self-auto px-2.5 py-1 rounded-full text-[11px] font-medium bg-emerald-50 text-emerald-800 border border-emerald-200">
          {publishedCount} published / {items.length} total
        </span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-4">
        {/* Form */}
        <form
          onSubmit={handleSubmit}
          data-testid="admin-student-story-form"
          className="lg:col-span-5 rounded-xl border border-slate-200 bg-white p-4 space-y-3 h-fit"
        >
          <div className="flex items-center justify-between">
            <h4 className="text-xs font-semibold text-slate-900">
              {editingId ? 'Edit Student Review' : 'Add Student Review'}
            </h4>
            {editingId && (
              <button
                type="button"
                onClick={resetForm}
                className="inline-flex items-center gap-1 text-[11px] text-slate-500 hover:text-slate-900 cursor-pointer"
              >
                <X className="w-3 h-3" />
                Cancel
              </button>
            )}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                Student Name <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                required
                value={studentName}
                onChange={(e) => setStudentName(e.target.value)}
                placeholder="e.g., Sarfraz"
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
            </div>

            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                University Name <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                required
                value={universityName}
                onChange={(e) => setUniversityName(e.target.value)}
                placeholder="e.g., Parul University"
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                Course &amp; Year
              </label>
              <input
                type="text"
                value={courseAndYear}
                onChange={(e) => setCourseAndYear(e.target.value)}
                placeholder="e.g., BA 2nd Year"
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
            </div>

            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                Review Date / Intake
              </label>
              <input
                type="text"
                value={reviewDate}
                onChange={(e) => setReviewDate(e.target.value)}
                placeholder="e.g., 2027"
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                Hometown / City
              </label>
              <input
                type="text"
                value={fromLocation}
                onChange={(e) => setFromLocation(e.target.value)}
                placeholder="e.g., Birgunj, Parsa"
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
            </div>

            <div className="space-y-1">
              <label className="text-[11px] font-medium text-slate-600">
                Rating
              </label>
              <select
                value={rating}
                onChange={(e) => setRating(Number(e.target.value))}
                className="w-full rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs bg-white focus:border-slate-400 focus:outline-none"
              >
                {[5, 4, 3, 2, 1].map((n) => (
                  <option key={n} value={n}>{n} Star{n > 1 ? 's' : ''}</option>
                ))}
              </select>
            </div>
          </div>

          {/* Profile Photo / Avatar */}
          <div className="space-y-1">
            <label className="text-[11px] font-medium text-slate-600">
              Profile Photo / Avatar (URL or Upload)
            </label>
            <div className="flex items-center gap-2">
              {avatarUrl ? (
                <img
                  src={avatarUrl}
                  alt="Avatar preview"
                  className="w-9 h-9 rounded-full object-cover border border-slate-200 shrink-0"
                />
              ) : (
                <div className="w-9 h-9 rounded-full bg-slate-100 border border-slate-200 shrink-0 flex items-center justify-center text-[10px] font-bold text-slate-500">
                  {(studentName || 'ST').slice(0, 2).toUpperCase()}
                </div>
              )}
              <input
                type="text"
                value={avatarUrl}
                onChange={(e) => setAvatarUrl(e.target.value)}
                placeholder="https://... or upload"
                className="flex-1 min-w-0 rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
              <label className="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-slate-200 bg-slate-50 hover:bg-slate-100 text-[11px] font-medium text-slate-700 cursor-pointer shrink-0">
                {uploadingField === 'avatar' ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <Upload className="w-3.5 h-3.5" />
                )}
                <span>Upload</span>
                <input
                  type="file"
                  accept="image/jpeg,image/png,image/webp,image/gif"
                  className="hidden"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (file) void handleUpload(file, 'avatar');
                    e.target.value = '';
                  }}
                />
              </label>
            </div>
          </div>

          {/* Display Mode */}
          <div className="space-y-1">
            <label className="text-[11px] font-medium text-slate-600">
              Display Mode
            </label>
            <div className="grid grid-cols-3 gap-1.5">
              {([
                { value: 'text', label: 'Text Only', icon: FileText },
                { value: 'video', label: 'Video Only', icon: Video },
                { value: 'both', label: 'Video + Text', icon: MessageSquareQuote }
              ] as const).map(({ value, label, icon: Icon }) => (
                <button
                  key={value}
                  type="button"
                  onClick={() => setDisplayMode(value)}
                  className={`inline-flex items-center justify-center gap-1 px-2 py-1.5 rounded-lg text-[11px] font-medium border transition cursor-pointer ${
                    displayMode === value
                      ? 'bg-[#0B2545] text-white border-[#0B2545]'
                      : 'bg-slate-50 text-slate-700 border-slate-200 hover:bg-slate-100'
                  }`}
                >
                  <Icon className="w-3 h-3" />
                  <span>{label}</span>
                </button>
              ))}
            </div>
          </div>

          {/* Optional Student Video */}
          <div className="space-y-1">
            <label className="text-[11px] font-medium text-slate-600">
              Student Video (Optional — MP4/WebM/MOV Upload or URL)
            </label>
            <div className="flex items-center gap-2">
              <input
                type="text"
                value={videoUrl}
                onChange={(e) => setVideoUrl(e.target.value)}
                placeholder="https://.../review.mp4 or upload"
                className="flex-1 min-w-0 rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs focus:border-slate-400 focus:outline-none"
              />
              <label className="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg border border-slate-200 bg-slate-50 hover:bg-slate-100 text-[11px] font-medium text-slate-700 cursor-pointer shrink-0">
                {uploadingField === 'video' ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <Upload className="w-3.5 h-3.5" />
                )}
                <span>Upload</span>
                <input
                  type="file"
                  accept="video/mp4,video/webm,video/quicktime"
                  className="hidden"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (file) void handleUpload(file, 'video');
                    e.target.value = '';
                  }}
                />
              </label>
            </div>
            {videoUrl && (
              <div className="rounded-lg overflow-hidden border border-slate-200 bg-slate-900 mt-1.5">
                <video
                  src={videoUrl}
                  muted
                  playsInline
                  controls
                  className="w-full max-h-36 object-cover"
                />
              </div>
            )}
          </div>

          {/* Review Text / Written Quote */}
          <div className="space-y-1">
            <label className="text-[11px] font-medium text-slate-600">
              Review Text / Written Quote {displayMode !== 'video' && <span className="text-rose-500">*</span>}
            </label>
            <textarea
              rows={3}
              required={displayMode === 'text'}
              value={quote}
              onChange={(e) => setQuote(e.target.value)}
              placeholder="Write the student's genuine review about fees, scholarships, hostel, or guidance..."
              className="w-full rounded-lg border border-slate-200 p-2.5 text-xs focus:border-slate-400 focus:outline-none"
            />
          </div>

          {/* Publish Toggle */}
          <label className="flex items-center gap-2 text-xs text-slate-700 cursor-pointer">
            <input
              type="checkbox"
              checked={isPublished}
              onChange={(e) => setIsPublished(e.target.checked)}
              className="rounded border-slate-300 text-emerald-600 focus:ring-emerald-500"
            />
            <span>Published (visible on the homepage immediately)</span>
          </label>

          <button
            type="submit"
            disabled={saving || uploadingField !== null}
            className="w-full inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-lg bg-[#0B2545] hover:bg-[#1E3A8A] disabled:opacity-60 text-white text-xs font-semibold transition cursor-pointer"
          >
            {saving ? (
              <Loader2 className="w-3.5 h-3.5 animate-spin" />
            ) : editingId ? (
              <Check className="w-3.5 h-3.5" />
            ) : (
              <Plus className="w-3.5 h-3.5" />
            )}
            <span>{editingId ? 'Save Changes' : 'Add Student Review'}</span>
          </button>
        </form>

        {/* Live List */}
        <div className="lg:col-span-7 rounded-xl border border-slate-200 bg-white overflow-hidden">
          <div className="px-4 py-3 border-b border-slate-100 flex items-center justify-between">
            <span className="text-xs font-semibold text-slate-900">
              All Student Reviews ({items.length})
            </span>
            <span className="text-[11px] text-slate-400">
              Use arrows to reorder cards on the homepage
            </span>
          </div>

          {loading ? (
            <div className="p-8 flex items-center justify-center gap-2 text-xs text-slate-500">
              <Loader2 className="w-4 h-4 animate-spin" />
              Loading student reviews...
            </div>
          ) : items.length === 0 ? (
            <div className="p-8 text-center text-xs text-slate-500">
              No student stories yet. Add your first review using the form on the left.
            </div>
          ) : (
            <div className="divide-y divide-slate-100 max-h-[620px] overflow-y-auto">
              {items.map((item, idx) => (
                <div
                  key={item.id}
                  data-testid={`admin-student-story-row-${item.id}`}
                  className="p-3.5 flex items-start gap-3 hover:bg-slate-50/70 transition"
                >
                  <div className="flex flex-col gap-0.5 shrink-0 pt-0.5">
                    <button
                      type="button"
                      disabled={idx === 0}
                      onClick={() => void handleMove(idx, -1)}
                      aria-label={`Move ${item.studentName} up`}
                      className="p-1 rounded text-slate-400 hover:text-slate-800 hover:bg-slate-200/70 disabled:opacity-30 cursor-pointer"
                    >
                      <ArrowUp className="w-3.5 h-3.5" />
                    </button>
                    <button
                      type="button"
                      disabled={idx === items.length - 1}
                      onClick={() => void handleMove(idx, 1)}
                      aria-label={`Move ${item.studentName} down`}
                      className="p-1 rounded text-slate-400 hover:text-slate-800 hover:bg-slate-200/70 disabled:opacity-30 cursor-pointer"
                    >
                      <ArrowDown className="w-3.5 h-3.5" />
                    </button>
                  </div>

                  {item.avatarUrl ? (
                    <img
                      src={item.avatarUrl}
                      alt={item.studentName}
                      className="w-11 h-11 rounded-full object-cover border border-slate-200 shrink-0"
                    />
                  ) : (
                    <div className="w-11 h-11 rounded-full bg-slate-100 border border-slate-200 flex items-center justify-center text-xs font-bold text-slate-600 shrink-0">
                      {(item.studentName || 'ST').slice(0, 2).toUpperCase()}
                    </div>
                  )}

                  <div className="min-w-0 flex-1 space-y-1">
                    <div className="flex flex-wrap items-center gap-1.5">
                      <span className="font-semibold text-xs text-slate-900">
                        {item.studentName}
                      </span>
                      <span
                        className={`px-1.5 py-0.5 rounded border text-[10px] font-medium ${
                          item.isPublished !== false
                            ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                            : 'bg-slate-100 text-slate-500 border-slate-200'
                        }`}
                      >
                        {item.isPublished !== false ? 'Published' : 'Hidden'}
                      </span>
                      <span className="px-1.5 py-0.5 rounded bg-blue-50 text-blue-700 border border-blue-200 text-[10px] font-medium capitalize">
                        {item.displayMode}
                      </span>
                      {item.videoUrl && (
                        <span className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded bg-purple-50 text-purple-700 border border-purple-200 text-[10px] font-medium">
                          <Video className="w-2.5 h-2.5" /> Video
                        </span>
                      )}
                    </div>

                    <p className="text-[11px] text-slate-600">
                      {item.universityName}
                      {item.courseAndYear ? ` — ${item.courseAndYear}` : ''}
                      {item.reviewDate ? ` · ${item.reviewDate}` : ''}
                    </p>

                    <div className="flex items-center gap-0.5 text-amber-400">
                      {Array.from({ length: item.rating || 5 }).map((_, i) => (
                        <Star key={i} className="w-3 h-3 fill-current" />
                      ))}
                    </div>

                    {item.quote && (
                      <p className="text-[11px] text-slate-500 line-clamp-2 italic">
                        &ldquo;{item.quote}&rdquo;
                      </p>
                    )}
                  </div>

                  <div className="flex items-center gap-1 shrink-0">
                    <button
                      type="button"
                      onClick={() => void handleTogglePublished(item)}
                      title={item.isPublished !== false ? 'Unpublish' : 'Publish'}
                      aria-label={item.isPublished !== false ? `Unpublish ${item.studentName}` : `Publish ${item.studentName}`}
                      className="p-1.5 rounded-md text-slate-500 hover:bg-slate-100 cursor-pointer"
                    >
                      {item.isPublished !== false ? (
                        <Eye className="w-3.5 h-3.5 text-emerald-600" />
                      ) : (
                        <EyeOff className="w-3.5 h-3.5 text-slate-400" />
                      )}
                    </button>
                    <button
                      type="button"
                      onClick={() => populateForm(item)}
                      aria-label={`Edit ${item.studentName}`}
                      className="p-1.5 rounded-md text-slate-500 hover:bg-slate-100 cursor-pointer"
                    >
                      <Edit3 className="w-3.5 h-3.5" />
                    </button>
                    {confirmDeleteId === item.id ? (
                      <div className="flex items-center gap-1">
                        <button
                          type="button"
                          onClick={() => void handleDelete(item.id)}
                          className="px-2 py-1 rounded bg-rose-600 text-white text-[10px] font-semibold cursor-pointer"
                        >
                          Delete
                        </button>
                        <button
                          type="button"
                          onClick={() => setConfirmDeleteId(null)}
                          className="px-1.5 py-1 rounded bg-slate-100 text-slate-600 text-[10px] cursor-pointer"
                        >
                          No
                        </button>
                      </div>
                    ) : (
                      <button
                        type="button"
                        onClick={() => setConfirmDeleteId(item.id)}
                        aria-label={`Delete ${item.studentName}`}
                        className="p-1.5 rounded-md text-slate-400 hover:text-rose-600 hover:bg-rose-50 cursor-pointer"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </section>
  );
};
