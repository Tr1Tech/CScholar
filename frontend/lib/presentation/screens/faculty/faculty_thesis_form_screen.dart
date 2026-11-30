import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/presentation/widgets/common/inline_retry.dart';
import 'package:frontend/presentation/widgets/common/discard_guard.dart';
import 'package:frontend/presentation/widgets/material/clay_progress.dart';
import 'package:frontend/presentation/widgets/material/neumorph_field.dart';
import 'package:frontend/presentation/widgets/material/neumorph_select.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/presentation/widgets/common/app_shell.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/selection_dialog.dart';
import 'package:frontend/presentation/widgets/common/thesis_form_kit.dart';
import 'package:frontend/presentation/widgets/common/page_header.dart';
import 'package:frontend/presentation/widgets/common/empty_state.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/common/revision_notice.dart';
import 'package:frontend/presentation/widgets/common/new_author_dialog.dart';
import 'package:frontend/presentation/widgets/faculty_sidebar.dart';
import 'package:frontend/presentation/widgets/faculty_topbar.dart';
import 'package:frontend/presentation/widgets/common/duplicate_dialog.dart';

/// Faculty: submit a new thesis, or edit your own draft. Creates always save
/// as a draft for admin review (the backend forces `draft` for faculty
/// regardless of what is sent); edits are limited to own drafts.
class FacultyThesisFormScreen extends ConsumerStatefulWidget {
  final int? thesisId;
  const FacultyThesisFormScreen({super.key, this.thesisId});

  @override
  ConsumerState<FacultyThesisFormScreen> createState() =>
      _FacultyThesisFormScreenState();
}

class _FacultyThesisFormScreenState
    extends ConsumerState<FacultyThesisFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _abstractCtrl = TextEditingController();
  final _keywordsCtrl = TextEditingController();
  String? _researchType;
  int? _programId;
  int? _yearId;
  final Set<int> _authorIds = {};
  final Set<int> _categoryIds = {};
  bool _submitting = false;
  int? _prefilledFor;
  String? _pdfUrl;
  String? _pdfFileName;
  bool _uploadingPdf = false;

  /// The record arrived with a return note, so saving is a resubmission, not a
  /// routine draft edit. Kept off the loaded object so `_submit` can word the
  /// confirmation without re-reading the provider.
  bool _hadRevisionNote = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _abstractCtrl.dispose();
    _keywordsCtrl.dispose();
    super.dispose();
  }

  /// True when the form holds typed work worth protecting.
  bool get _hasDraftInput =>
      _titleCtrl.text.trim().isNotEmpty ||
      _abstractCtrl.text.trim().isNotEmpty ||
      _keywordsCtrl.text.trim().isNotEmpty ||
      _researchType != null ||
      _programId != null ||
      _yearId != null ||
      _authorIds.isNotEmpty ||
      _categoryIds.isNotEmpty ||
      _pdfUrl != null;

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.thesisId != null;
    final me = ref.watch(currentUserProvider);

    // Edit mode: prefill once the thesis loads. Only own drafts are editable
    // (the backend enforces the same rule).
    Thesis? loaded;
    if (isEdit) {
      final existing = ref.watch(thesisProvider(widget.thesisId!));
      loaded = existing.value;
      if (loaded != null && _prefilledFor != loaded.id) {
        _prefilledFor = loaded.id;
        final t = loaded;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _titleCtrl.text = t.title;
            _abstractCtrl.text = t.abstract;
            _researchType = t.researchType;
            _programId = t.programId;
            _yearId = t.academicYearId;
            _authorIds
              ..clear()
              ..addAll((t.authors ?? []).map((a) => a.id));
            _categoryIds
              ..clear()
              ..addAll((t.categories ?? []).map((c) => c.id));
            _keywordsCtrl.text = (t.keywords ?? [])
                .map((k) => k.term)
                .join(', ');
            _pdfUrl ??= t.pdfUrl;
            _pdfFileName ??= t.pdfUrl != null ? 'Attached manuscript' : null;
            _hadRevisionNote =
                t.isReturnedForRevision || t.isResubmitted;
          });
        });
      }
    }
    final notMine =
        isEdit &&
        loaded != null &&
        (loaded.status != 'draft' ||
            (loaded.creatorId != null && loaded.creatorId != me?.id));

    // The admin's name, so the notice says who asked for the change.
    String? revisionReviewer;
    for (final review in loaded?.reviews ?? const <ThesisReview>[]) {
      if ((review.notes ?? '').trim().isNotEmpty) {
        revisionReviewer = review.reviewerName;
        break;
      }
    }

    final body = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: _hadRevisionNote
                ? 'Revise and resubmit'
                : isEdit
                ? 'Edit thesis record'
                : 'New thesis record',
            subtitle: _hadRevisionNote
                ? 'Apply the reviewer’s notes, then send it back for review.'
                : 'Register the manuscript, classify it, and credit the people behind it.',
            action: const ThesisRequiredNote(),
          ),
          const SizedBox(height: 20),
          if (notMine)
            EmptyState(
              icon: Icons.lock_outline,
              title: 'Not editable',
              message: 'Only drafts you submitted can be edited.',
              actionLabel: 'Back to my theses',
              onAction: () => context.go('/faculty/theses'),
            )
          else
            CScholarCard(
              padding: const EdgeInsets.fromLTRB(26, 6, 26, 24),
              child: Form(
                key: _formKey,
                child: StaggerColumn(
                  pitch: MotionPitch.page,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (loaded != null && _hadRevisionNote)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: RevisionNotice(
                          notes: loaded.reviewNotes!,
                          resubmitted: loaded.isResubmitted,
                          reviewerName: revisionReviewer,
                          returnedAt: loaded.lastReturnedAt,
                        ),
                      ),
                    ThesisFormSection(
                      first: true,
                      title: 'Thesis details',
                      meta: '2 required',
                      children: [
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Title',
                            required: true,
                          ),
                          child: NeumorphField(
                            controller: _titleCtrl,
                            hintText: 'Enter the complete thesis title',
                            minLines: 2,
                            maxLines: 4,
                            textStyle: CScholarTextStyles.heading(
                              16,
                              FontWeight.w700,
                              CScholarColors.textPrimary,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Title is required'
                                : null,
                          ),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Abstract',
                            required: true,
                          ),
                          child: NeumorphField(
                            controller: _abstractCtrl,
                            maxLines: 6,
                            hintText: 'Summary of the study, its method, and its conclusions',
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Abstract is required'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    ThesisFormSection(
                      title: 'Classification',
                      meta: '4 required',
                      children: [
                        ThesisFormTwoUp(
                          ThesisFormField(
                            label: const ThesisFormLabel(
                              text: 'Program',
                              required: true,
                            ),
                            child: _programField(),
                          ),
                          ThesisFormField(
                            label: const ThesisFormLabel(
                              text: 'Academic year',
                              required: true,
                            ),
                            child: _yearField(),
                          ),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Research type',
                            required: true,
                          ),
                          child: _researchTypeField(),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Categories',
                            required: true,
                            note: 'choose all that apply',
                          ),
                          child: _categoriesField(),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(text: 'Keywords'),
                          child: NeumorphField(
                            controller: _keywordsCtrl,
                            hintText: 'comma or semicolon separated',
                          ),
                        ),
                      ],
                    ),
                    ThesisFormSection(
                      title: 'People',
                      meta: '2 required',
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // A Wrap, not a Row: "New author" pins to the far
                            // right, and drops below the label rather than
                            // overflowing at 200% text.
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                const ThesisFormLabel(
                                  text: 'Authors',
                                  required: true,
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        CScholarColors.primaryGreen,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    textStyle: CScholarTextStyles.body(
                                      11,
                                      FontWeight.w700,
                                      CScholarColors.primaryGreen,
                                    ),
                                  ),
                                  onPressed: _addAuthor,
                                  icon: const Icon(
                                    Icons.person_add_alt_1,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'New author',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            _authorsField(),
                          ],
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Adviser',
                            required: true,
                          ),
                          child: _adviserField(),
                        ),
                      ],
                    ),
                    ThesisFormSection(
                      title: 'Manuscript file',
                      meta: 'optional',
                      children: [
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'PDF manuscript',
                            note: 'up to 50 MB',
                          ),
                          child: ThesisFileField(
                            fileName: _pdfFileName,
                            uploading: _uploadingPdf,
                            onPick: _pickAndUploadPdf,
                            // Edit mode: the server already linked the file,
                            // and a faculty update cannot unlink it.
                            onRemove: widget.thesisId == null
                                ? () => setState(() {
                                    _pdfUrl = null;
                                    _pdfFileName = null;
                                  })
                                : null,
                          ),
                        ),
                      ],
                    ),
                    ThesisFormActions(
                      note: 'The record stays a draft until it is published.',
                      children: [
                        ThesisQuietButton(
                          label: 'Cancel',
                          onPressed: () async {
                            if (!await confirmDiscardChanges(
                              context,
                              hasChanges: _hasDraftInput,
                              actionLabel: 'my theses',
                            )) {
                              return;
                            }
                            if (context.mounted) {
                              context.go('/faculty/theses');
                            }
                          },
                        ),
                        NeumorphButton(
                          compact: true,
                          flat: true,
                          onPressed: _submitting ? null : _submit,
                          loading: _submitting,
                          label: _submitting
                              ? 'Saving...'
                              : _hadRevisionNote
                              ? 'Resubmit for review'
                              : (isEdit ? 'Save changes' : 'Submit for review'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    return CScholarShell(
      sidebar: const FacultySidebar(currentPath: '/faculty/theses'),
      topbar: FacultyTopbar(user: me),
      mobileTitle: isEdit ? 'Edit Thesis' : 'New Thesis',
      backRoute: '/faculty/theses',
      maxWidth: 920,
      child: body,
    );
  }

  Widget _researchTypeField() {
    final types = ref.watch(researchTypesProvider);
    return types.when(
      data: (list) => NeumorphSelect<String>(
        // The draft is prefilled after the first build; the FormField only
        // reads initialValue when it is created, so re-key on the loaded value.
        key: ValueKey('type-$_researchType'),
        initialValue: _researchType,
        hintText: 'Select research type',
        items: list
            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
            .toList(),
        onChanged: (v) => setState(() => _researchType = v),
        validator: (v) => v == null ? 'Select a research type' : null,
      ),
      loading: () => const ClayLoader(height: 8),
      error: (e, _) => InlineRetry(
        message: userFacingError(
          e,
          fallback: 'Research types could not be loaded.',
        ),
        onRetry: () => ref.invalidate(researchTypesProvider),
      ),
    );
  }

  Widget _programField() {
    final programs = ref.watch(programsProvider);
    return programs.when(
      data: (list) => NeumorphSelect<int>(
        key: ValueKey('program-$_programId'),
        initialValue: _programId,
        hintText: 'Select program',
        items: list
            .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
            .toList(),
        onChanged: (v) => setState(() => _programId = v),
        validator: (v) => v == null ? 'Select a program' : null,
      ),
      loading: () => const ClayLoader(height: 8),
      error: (e, _) => InlineRetry(
        message: userFacingError(e, fallback: 'Programs could not be loaded.'),
        onRetry: () => ref.invalidate(programsProvider),
      ),
    );
  }

  Widget _yearField() {
    final years = ref.watch(academicYearsProvider);
    return years.when(
      data: (list) => NeumorphSelect<int>(
        key: ValueKey('year-$_yearId'),
        initialValue: _yearId,
        hintText: 'Select academic year',
        items: list
            .map((y) => DropdownMenuItem(value: y.id, child: Text(y.label)))
            .toList(),
        onChanged: (v) => setState(() => _yearId = v),
        validator: (v) => v == null ? 'Select an academic year' : null,
      ),
      loading: () => const ClayLoader(height: 8),
      error: (e, _) => InlineRetry(
        message: userFacingError(
          e,
          fallback: 'Academic years could not be loaded.',
        ),
        onRetry: () => ref.invalidate(academicYearsProvider),
      ),
    );
  }

  Widget _adviserField() {
    final me = ref.watch(currentUserProvider);
    // Always the signed-in faculty member: the API records this account's
    // adviser row and ignores any adviser the client sends. Read-only here so
    // the form cannot imply a choice that does not exist.
    final name = me?.adviserName ?? me?.username ?? 'You';
    return AdviserField(
      name: name,
      subtitle: 'You are the adviser on this record',
      locked: true,
    );
  }

  Future<void> _addAuthor() async {
    final author = await showNewAuthorDialog(context);
    if (author == null || !mounted) return;
    setState(() => _authorIds.add(author.id));
  }

  Widget _authorsField() {
    final authors = ref.watch(authorsProvider);
    return authors.when(
      data: (list) {
        final byId = {for (final a in list) a.id: a};
        final selected = [
          for (final id in _authorIds)
            if (byId[id] != null) byId[id]!.fullName,
        ];
        return SelectionField(
          values: selected,
          emptyLabel: 'Search or select authors',
          subtitle: 'Filter by program',
          icon: Icons.people_outline,
          onTap: () => _openAuthorDialog(list),
          onRemove: (name) => setState(
            () => _authorIds.removeWhere((id) => byId[id]?.fullName == name),
          ),
        );
      },
      loading: () => const ClayLoader(height: 8),
      error: (e, _) => InlineRetry(
        message: userFacingError(e, fallback: 'Authors could not be loaded.'),
        onRetry: () => ref.invalidate(authorsProvider),
      ),
    );
  }

  Future<void> _openAuthorDialog(List<Author> authors) async {
    final result = await showSelectionDialog(
      context,
      title: 'Select authors',
      searchHint: 'Search authors',
      options: [
        for (final author in authors)
          SelectionOption(
            id: author.id,
            label: author.fullName,
            subtitle:
                '${author.programs.isEmpty ? '' : '${author.programs.join(', ')} · '}'
                '${author.thesisCount} '
                '${author.thesisCount == 1 ? 'study' : 'studies'}',
            groups: author.programs,
          ),
      ],
      selected: _authorIds,
      maxWidth: 560,
      height: 640,
      applyNoun: 'author',
      emptyTitle: 'No author matches',
    );
    if (result == null || !mounted) return;
    setState(() {
      _authorIds
        ..clear()
        ..addAll(result);
    });
  }

  Widget _categoriesField() {
    final categories = ref.watch(categoriesProvider);
    return categories.when(
      data: (list) {
        final byId = {for (final c in list) c.id: c};
        final selected = [
          for (final id in _categoryIds)
            if (byId[id] != null) byId[id]!.name,
        ];
        return SelectionField(
          values: selected,
          emptyLabel: 'Choose categories',
          icon: Icons.category_outlined,
          onTap: () => _openCategoryDialog(list),
          onRemove: (name) => setState(
            () => _categoryIds.removeWhere((id) => byId[id]?.name == name),
          ),
        );
      },
      loading: () => const ClayLoader(height: 8),
      error: (e, _) => InlineRetry(
        message: userFacingError(
          e,
          fallback: 'Categories could not be loaded.',
        ),
        onRetry: () => ref.invalidate(categoriesProvider),
      ),
    );
  }

  Future<void> _openCategoryDialog(List<Category> categories) async {
    final result = await showSelectionDialog(
      context,
      title: 'Select categories',
      options: [
        for (final category in categories)
          SelectionOption(
            id: category.id,
            label: category.name,
            subtitle:
                '${category.thesisCount} '
                '${category.thesisCount == 1 ? 'study' : 'studies'}',
          ),
      ],
      selected: _categoryIds,
      maxWidth: 460,
      height: 480,
      applyNoun: 'category',
      emptyTitle: 'No category matches',
    );
    if (result == null || !mounted) return;
    setState(() {
      _categoryIds
        ..clear()
        ..addAll(result);
    });
  }

  Future<void> _pickAndUploadPdf() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not read the PDF file. Try a smaller file.'),
          ),
        );
      }
      return;
    }
    setState(() => _uploadingPdf = true);
    try {
      final response = await ref
          .read(uploadApiProvider)
          .uploadPdf(bytes, file.name, thesisId: widget.thesisId);
      if (!mounted) return;
      setState(() {
        // Edit mode: the server already linked it to the thesis record.
        // Create mode: carried into the submission payload (validated server-side).
        _pdfUrl = response.pdfUrl;
        _pdfFileName = file.name;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.thesisId == null
                ? 'PDF ready. It attaches when you submit'
                : 'Manuscript replaced',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userFacingError(
              e,
              fallback: "The PDF couldn't be uploaded. Check the file and your connection, then try again.",
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingPdf = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_authorIds.isEmpty || _categoryIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one author and one category.'),
        ),
      );
      return;
    }
    if (_uploadingPdf) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wait for the PDF upload to finish')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final keywords = _keywordsCtrl.text
          .split(RegExp(r'[,;]'))
          .map((k) => k.trim())
          .where((k) => k.isNotEmpty)
          .toList();
      if (widget.thesisId != null) {
        await ref
            .read(thesisApiProvider)
            .update(
              widget.thesisId!,
              ThesisFormPayload(
                title: _titleCtrl.text.trim(),
                abstract_: _abstractCtrl.text.trim(),
                programId: _programId!,
                academicYearId: _yearId!,
                researchType: _researchType!,
                authorIds: _authorIds.toList(),
                categoryIds: _categoryIds.toList(),
                keywordTerms: keywords,
              ),
            );
        ref.invalidate(thesisDetailProvider(widget.thesisId!));
        final fresh = await ref.refresh(facultyThesesProvider.future);
        if (mounted) {
          final ok = fresh.any((t) => t.id == widget.thesisId);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                ok
                    ? (_hadRevisionNote
                          ? 'Resubmitted for review. An admin will review the revision'
                          : 'Draft saved')
                    : 'Saved on server, but the list did not refresh. Reload the page.',
              ),
              backgroundColor: ok ? CScholarColors.success : null,
            ),
          );
          context.go('/faculty/theses');
        }
      } else {
        ThesisFormPayload buildPayload({bool confirmDuplicate = false}) =>
            ThesisFormPayload(
              title: _titleCtrl.text.trim(),
              abstract_: _abstractCtrl.text.trim(),
              programId: _programId!,
              academicYearId: _yearId!,
              researchType: _researchType!,
              authorIds: _authorIds.toList(),
              categoryIds: _categoryIds.toList(),
              keywordTerms: keywords,
              pdfUrl: _pdfUrl,
              status: 'draft',
              confirmDuplicate: confirmDuplicate,
            );
        try {
          await ref.read(thesisApiProvider).create(buildPayload());
        } catch (e) {
          final dupes = parseDuplicateCandidates(e);
          if (dupes.isEmpty || !mounted) rethrow;
          final confirmed = await showDuplicateConfirmDialog(context, dupes);
          if (confirmed != true || !mounted) return;
          await ref
              .read(thesisApiProvider)
              .create(buildPayload(confirmDuplicate: true));
        }
        ref.invalidate(facultyThesesProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Draft submitted. An admin will review it'),
              backgroundColor: CScholarColors.success,
            ),
          );
          context.go('/faculty/theses');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                e,
                fallback: "We couldn't submit this draft. Your work is still here; check your connection and try again.",
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
