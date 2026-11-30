import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/core/utils/user_facing_error.dart';
import 'package:frontend/presentation/widgets/common/inline_retry.dart';
import 'package:frontend/presentation/widgets/common/discard_guard.dart';
import 'package:frontend/presentation/widgets/material/neumorph_field.dart';
import 'package:frontend/presentation/widgets/material/neumorph_controls.dart';
import 'package:frontend/presentation/widgets/material/neumorph_select.dart';
import 'package:frontend/presentation/widgets/material/clay_progress.dart';
import 'package:frontend/presentation/widgets/material/glass_panel.dart';
import 'package:frontend/presentation/widgets/common/selection_dialog.dart';
import 'package:frontend/presentation/widgets/common/thesis_form_kit.dart';
import 'package:frontend/presentation/widgets/common/cscholar_card.dart';
import 'package:frontend/presentation/widgets/common/page_header.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/models/thesis.dart';
import 'package:frontend/presentation/widgets/common/app_shell.dart';
import 'package:frontend/presentation/widgets/common/motion.dart';
import 'package:frontend/presentation/widgets/admin_sidebar.dart';
import 'package:frontend/presentation/widgets/admin_topbar.dart';
import 'package:frontend/presentation/widgets/common/duplicate_dialog.dart';
import 'package:frontend/presentation/widgets/common/new_author_dialog.dart';
import 'package:file_picker/file_picker.dart';

class AdminAddEditThesisScreen extends ConsumerStatefulWidget {
  final int? thesisId;
  const AdminAddEditThesisScreen({super.key, this.thesisId});

  @override
  ConsumerState<AdminAddEditThesisScreen> createState() =>
      _AdminAddEditThesisScreenState();
}

class _AdminAddEditThesisScreenState
    extends ConsumerState<AdminAddEditThesisScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _abstractCtrl = TextEditingController();
  final _keywordsCtrl = TextEditingController();

  // All option lists are loaded from the database; IDs submitted are real DB IDs.
  Program? _program;
  AcademicYear? _year;
  String? _researchType;
  Adviser? _adviser;
  final Set<int> _categoryIds = {};
  final Set<int> _authorIds = {};
  bool _isSubmitting = false;
  bool _isUploadingPdf = false;

  String? _submitError;
  String? _pdfFileName;
  int? _pdfFileSize;
  String? _pdfUrl;

  /// The loaded record, kept for the danger zone. Edit fields live in
  /// controllers, but purging needs the id, title, and current status.
  Thesis? _thesis;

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
      _program != null ||
      _year != null ||
      _researchType != null ||
      _adviser != null ||
      _categoryIds.isNotEmpty ||
      _authorIds.isNotEmpty ||
      _pdfUrl != null;

  @override
  void initState() {
    super.initState();
    if (widget.thesisId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadThesis());
    }
  }

  Future<void> _loadThesis() async {
    try {
      final thesisAsync = await ref.read(
        thesisDetailProvider(widget.thesisId!).future,
      );
      if (!mounted || thesisAsync == null) return;
      final thesis = thesisAsync;
      setState(() {
        _thesis = thesis;
        _titleCtrl.text = thesis.title;
        _abstractCtrl.text = thesis.abstract;
        _keywordsCtrl.text =
            thesis.keywords?.map((k) => k.term).join('; ') ?? '';
        _program = thesis.program;
        _year = thesis.academicYear;
        _researchType = thesis.researchType;
        _adviser = thesis.advisers?.isNotEmpty == true
            ? thesis.advisers!.first
            : null;
        _categoryIds
          ..clear()
          ..addAll((thesis.categories ?? []).map((c) => c.id));
        _authorIds.clear();
        if (thesis.authors != null) {
          _authorIds.addAll(thesis.authors!.map((a) => a.id));
        }
        _pdfUrl = thesis.pdfUrl;
        if (_pdfUrl != null) {
          // Extract filename from pdf_url
          _pdfFileName = _pdfUrl!.split('/').last;
        }
      });
    } catch (e) {
      // Offline, or the id no longer exists. The form stays empty and says so
      // instead of throwing out of a post-frame callback nobody awaits (which
      // is an unhandled async error, not a red banner).
      if (!mounted) return;
      setState(
        () => _submitError = userFacingError(
          e,
          fallback: 'This thesis could not be loaded. It may have been removed, or the connection failed.',
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isSubmitting) return;
    if (_program == null ||
        _year == null ||
        _researchType == null ||
        _adviser == null ||
        _categoryIds.isEmpty ||
        _authorIds.isEmpty) {
      setState(
        () => _submitError = 'Please select a program, academic year, research type, adviser, at least one category, and at least one author.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final api = ref.read(thesisApiProvider);
    ThesisFormPayload buildPayload({bool confirmDuplicate = false}) =>
        ThesisFormPayload(
          title: _titleCtrl.text.trim(),
          abstract_: _abstractCtrl.text.trim(),
          programId: _program!.id,
          academicYearId: _year!.id,
          researchType: _researchType!,
          authorIds: _authorIds.toList(),
          adviserId: _adviser?.id,
          categoryIds: _categoryIds.toList(),
          keywordTerms: _keywordsCtrl.text
              .split(RegExp(r'[,;]'))
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
          pdfUrl: _pdfUrl,
          // New records start as drafts, exactly like bulk import. The admin
          // approves and publishes from the management list, so "nothing goes
          // public without review" stays true for every entry path. Edits keep
          // the current status (null = unchanged).
          status: widget.thesisId == null ? 'draft' : null,
          confirmDuplicate: confirmDuplicate,
        );

    try {
      if (widget.thesisId != null) {
        await api.update(widget.thesisId!, buildPayload());
      } else {
        try {
          await api.create(buildPayload());
        } catch (e) {
          final dupes = parseDuplicateCandidates(e);
          if (dupes.isEmpty || !mounted) rethrow;
          final confirmed = await showDuplicateConfirmDialog(context, dupes);
          if (confirmed != true || !mounted) {
            setState(() => _isSubmitting = false);
            return;
          }
          await api.create(buildPayload(confirmDuplicate: true));
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.thesisId == null
                ? 'Saved as a draft. Approve and publish it from the list.'
                : 'Thesis updated successfully!',
          ),
        ),
      );
      // Refresh the thesis list so the new one appears
      ref.invalidate(thesisListProvider(const ThesisListParams()));
      context.go('/admin/thesis/management');
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _submitError = userFacingError(
          e,
          fallback: "We couldn't save this thesis. Check your connection and try again.",
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Break-glass removal. A record that was ever published or accessioned is
  /// refused by the normal delete, so this is the only in-app path that can
  /// destroy one. The reason is required; the server stores it in the
  /// append-only audit log as the tombstone.
  Widget _dangerZone(Thesis thesis) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CScholarColors.errorLight,
        borderRadius: BorderRadius.circular(CScholarRadius.md),
        border: Border.all(color: CScholarColors.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DANGER ZONE',
            style: CScholarTextStyles.body(
              11,
              FontWeight.w700,
              CScholarColors.error,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'A study can be deleted from the list only while it is a draft '
            'that was never published. This record is kept because it was '
            'published before, carries a library accession number, or has '
            'moved past draft. Archiving withdraws it from public view and '
            'keeps the record. Purging destroys the study, its PDF, '
            'authorship links, and review history for good.',
            style: CScholarTextStyles.body(
              12,
              FontWeight.w400,
              CScholarColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          NeumorphButton(
            label: 'Purge this record',
            icon: Icons.delete_forever_outlined,
            danger: true,
            compact: true,
            onPressed: () => _confirmPurge(thesis),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmPurge(Thesis thesis) async {
    final reasonCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String? reasonError;
    String? confirmError;
    String? passwordError;
    String? actionError;
    var busy = false;
    var showPassword = false;

    final purged = await showClayDialog<bool>(
      context: context,
      // An irreversible action is not something a stray scrim tap should close
      // mid-flight. Cancel is disabled while the request runs, so nothing can
      // dismiss the dialog out from under a purge that is already in progress.
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          /// Clear every error, then keep only the ones a caller names, so a
          /// stale message never sits beside a fresh one.
          void showErrors({
            String? reason,
            String? confirm,
            String? password,
            String? action,
          }) {
            reasonError = reason;
            confirmError = confirm;
            passwordError = password;
            actionError = action;
          }

          /// Validate the three gates, then let the server destroy the record.
          ///
          /// The request runs while the dialog is still open: a wrong password
          /// re-prompts instead of closing and discarding the reason that was
          /// already typed. The server answers 403, not 401, for that case,
          /// because the client ends the whole session on any 401.
          Future<void> submit() async {
            final reason = reasonCtrl.text.trim();
            final typed = confirmCtrl.text.trim();
            final password = passwordCtrl.text;

            if (reason.length < 10) {
              setDialog(
                () => showErrors(
                  reason: 'Give a reason of at least 10 characters',
                ),
              );
              return;
            }
            if (typed != 'PURGE') {
              setDialog(() => showErrors(confirm: 'Type PURGE exactly'));
              return;
            }
            if (password.isEmpty) {
              setDialog(
                () => showErrors(password: 'Enter your password to confirm'),
              );
              return;
            }

            setDialog(() {
              showErrors();
              busy = true;
            });
            try {
              await ref
                  .read(thesisApiProvider)
                  .purge(thesis.id, reason, password);
              // Both the screen and the dialog must still be on screen: the
              // admin may have closed the dialog while the request was running.
              if (!mounted || !ctx.mounted) return;
              // Never leave the typed password sitting in a controller.
              passwordCtrl.clear();
              Navigator.pop(ctx, true);
            } catch (e) {
              if (!mounted) return;
              final detail = apiErrorDetail(e);
              setDialog(() {
                busy = false;
                if (e is ApiException && e.statusCode == 403) {
                  showErrors(
                    password: detail ??
                        'That password is not correct. Nothing was changed.',
                  );
                } else if (e is ApiException && e.statusCode == 429) {
                  showErrors(
                    action: detail ??
                        'Too many failed attempts. Wait 15 minutes, then try '
                            'again.',
                  );
                } else {
                  showErrors(
                    action: userFacingError(
                      e,
                      fallback: "The record wasn't purged. Check your "
                          'connection and try again.',
                    ),
                  );
                }
              });
            }
          }

          return GlassDialog(
            title: const Text('Purge record permanently'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              // Stretch, not start: every gate fills the panel's inner width, so
              // the three fields can never disagree about their right edge. A
              // Column that hugs its children would let one field's intrinsic
              // width set its own size.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '"${thesis.title}" will be destroyed: the study, its PDF, '
                  'authorship links, embeddings, and review history. This '
                  'cannot be undone. If it only needs to leave public view, '
                  'archive it instead.',
                  style: CScholarTextStyles.body(
                    12.5,
                    FontWeight.w400,
                    CScholarColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                NeumorphField(
                  controller: reasonCtrl,
                  label: 'Reason *',
                  hintText:
                      'Why must this record cease to exist? (10+ characters)',
                  // One line at rest so the three gates read as one column, then
                  // grows to three lines as the reason is typed. minLines must be
                  // explicit: omitted, a multiline TextField defaults it to
                  // maxLines and the field opens three lines tall.
                  minLines: 1,
                  maxLines: 3,
                  enabled: !busy,
                  errorText: reasonError,
                ),
                const SizedBox(height: 12),
                NeumorphField(
                  controller: confirmCtrl,
                  label: 'Type PURGE to confirm *',
                  hintText: 'PURGE',
                  enabled: !busy,
                  errorText: confirmError,
                ),
                const SizedBox(height: 12),
                // The token proves the session, not the person. The server
                // re-checks this against the admin's own account, so a session
                // left open on a shared desk cannot destroy a record.
                NeumorphField(
                  controller: passwordCtrl,
                  label: 'Your password *',
                  hintText: 'Re-enter the password you signed in with',
                  obscureText: !showPassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  enabled: !busy,
                  errorText: passwordError,
                  onSubmitted: (_) => submit(),
                  // A typo costs one of the five attempts before the throttle
                  // locks the pair, so the field offers the same reveal control
                  // the change-password dialog uses.
                  suffixIcon: IconButton(
                    tooltip: showPassword ? 'Hide password' : 'Show password',
                    icon: MorphIcon(
                      icon: Icons.visibility_outlined,
                      selectedIcon: Icons.visibility_off_outlined,
                      selected: showPassword,
                      color: CScholarColors.textMuted,
                      selectedColor: CScholarColors.textMuted,
                      size: 18,
                    ),
                    onPressed: () =>
                        setDialog(() => showPassword = !showPassword),
                  ),
                ),
                if (actionError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    actionError!,
                    style: CScholarTextStyles.body(
                      12,
                      FontWeight.w600,
                      CScholarColors.error,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              NeumorphButton(
                onPressed: busy ? null : () => Navigator.pop(ctx, false),
                label: 'Cancel',
                gel: false,
              ),
              NeumorphButton(
                loading: busy,
                onPressed: busy ? null : submit,
                label: 'Purge permanently',
                danger: true,
              ),
            ],
          );
        },
      ),
    );
    if (purged != true || !mounted) return;

    // The server already destroyed the record; this only refreshes what the
    // admin sees next and takes them back to the list.
    ref.invalidate(thesisDetailProvider(thesis.id));
    ref.invalidate(thesisListProvider(const ThesisListParams()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Thesis purged permanently')),
    );
    context.go('/admin/thesis/management');
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.thesisId != null;
    return CScholarShell(
      sidebar: const AdminSidebar(currentPath: '/admin/thesis/management'),
      topbar: const AdminTopbar(),
      mobileTitle: isEdit ? 'Edit Thesis' : 'Add Thesis',
      backRoute: '/admin/thesis/management',
      maxWidth: 920,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/admin/thesis/management'),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: Text(
                    'Back to list',
                    style: CScholarTextStyles.body(
                      12.5,
                      FontWeight.w600,
                      CScholarColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PageHeader(
                title: isEdit ? 'Edit thesis record' : 'New thesis record',
                subtitle: 'Register the manuscript, classify it, and credit the people behind it.',
                action: const ThesisRequiredNote(),
              ),
              const SizedBox(height: 20),
              CScholarCard(
                padding: const EdgeInsets.fromLTRB(26, 6, 26, 24),
                child: StaggerColumn(
                  pitch: MotionPitch.page,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                                ? 'Please enter thesis title'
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
                                ? 'Please provide the abstract'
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
                            child: _programDropdown(),
                          ),
                          ThesisFormField(
                            label: const ThesisFormLabel(
                              text: 'Academic year',
                              required: true,
                            ),
                            child: _academicYearDropdown(),
                          ),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Research type',
                            required: true,
                          ),
                          child: _researchTypeDropdown(),
                        ),
                        ThesisFormField(
                          label: const ThesisFormLabel(
                            text: 'Categories',
                            required: true,
                            note: 'choose all that apply',
                          ),
                          child: _categoriesField(),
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
                            fileMeta: _pdfFileSize != null
                                ? '${(_pdfFileSize! / 1024).toStringAsFixed(1)} KB'
                                : null,
                            uploading: _isUploadingPdf,
                            onPick: _pickAndUploadPdf,
                            onRemove: () => setState(() {
                              _pdfUrl = null;
                              _pdfFileName = null;
                              _pdfFileSize = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                    if (_submitError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CScholarColors.errorLight,
                            borderRadius: BorderRadius.circular(
                              CScholarRadius.md,
                            ),
                            border: Border.all(
                              color: CScholarColors.error.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: Text(
                            _submitError!,
                            style: CScholarTextStyles.body(
                              12,
                              FontWeight.w500,
                              CScholarColors.error,
                            ),
                          ),
                        ),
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
                              actionLabel: 'thesis management',
                            )) {
                              return;
                            }
                            if (context.mounted) {
                              context.go('/admin/thesis/management');
                            }
                          },
                        ),
                        NeumorphButton(
                          compact: true,
                          flat: true,
                          onPressed: _isSubmitting ? null : _submit,
                          loading: _isSubmitting,
                          label: _isSubmitting
                              ? 'Saving...'
                              : (isEdit ? 'Save changes' : 'Create record'),
                        ),
                      ],
                    ),
                    // Deliberately below the form and away from the row
                    // actions: this is the only in-app way to destroy a record
                    // that delete refuses. A plain never-published draft is
                    // deletable from the list, so it gets a pointer there
                    // instead of a second, stronger removal action.
                    if (_thesis != null) ...[
                      const SizedBox(height: 40),
                      if (_thesis!.status == 'draft' && !_thesis!.retained)
                        Text(
                          'This draft has never been published, so it can be '
                          'deleted from Thesis Management. Purge is only for '
                          'records the list cannot delete.',
                          style: CScholarTextStyles.body(
                            11.5,
                            FontWeight.w400,
                            CScholarColors.textMuted,
                          ),
                        )
                      else
                        _dangerZone(_thesis!),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadPdf() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (files.isEmpty) return;

    final file = files.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    setState(() => _isUploadingPdf = true);

    try {
      final api = ref.read(uploadApiProvider);
      final response = await api.uploadPdf(
        bytes,
        file.name,
        thesisId: widget.thesisId,
      );
      if (!mounted) return;
      setState(() {
        _pdfUrl = response.pdfUrl;
        _pdfFileName = file.name;
        _pdfFileSize = bytes.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF uploaded successfully!')),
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
      if (mounted) setState(() => _isUploadingPdf = false);
    }
  }

  Widget _formLoading() {
    // System-owned indeterminate chrome: recessed clay track + gel sweep,
    // with the reduced-motion policy — not a bare Material spinner.
    return const ClayLoader(height: 8);
  }

  Widget _programDropdown() {
    return Consumer(
      builder: (context, ref, _) {
        final programsAsync = ref.watch(programsProvider);
        return programsAsync.when(
          data: (programs) {
            if (programs.isEmpty) return const Text('No programs available');
            return NeumorphSelect<Program>(
              // The record arrives after the first build. Without a key the
              // FormField keeps the null it was created with and the edit
              // form shows the placeholder; re-keying adopts the loaded value.
              key: ValueKey('program-${_program?.id}'),
              initialValue:
                  _program != null && programs.any((p) => p.id == _program!.id)
                  ? programs.firstWhere((p) => p.id == _program!.id)
                  : null,
              items: programs
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text('${p.name} (${p.code})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _program = v),
              validator: (v) => v == null ? 'Select a program' : null,
              hintText: 'Select program',
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Programs could not be loaded.',
            ),
            onRetry: () => ref.invalidate(programsProvider),
          ),
        );
      },
    );
  }

  Widget _academicYearDropdown() {
    return Consumer(
      builder: (context, ref, _) {
        final yearsAsync = ref.watch(academicYearsProvider);
        return yearsAsync.when(
          data: (years) {
            if (years.isEmpty) return const Text('No academic years available');
            return NeumorphSelect<AcademicYear>(
              key: ValueKey('year-${_year?.id}'),
              initialValue: _year != null && years.any((y) => y.id == _year!.id)
                  ? years.firstWhere((y) => y.id == _year!.id)
                  : null,
              items: years
                  .map((y) => DropdownMenuItem(value: y, child: Text(y.label)))
                  .toList(),
              onChanged: (v) => setState(() => _year = v),
              validator: (v) => v == null ? 'Select an academic year' : null,
              hintText: 'Select academic year',
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Academic years could not be loaded.',
            ),
            onRetry: () => ref.invalidate(academicYearsProvider),
          ),
        );
      },
    );
  }

  Widget _researchTypeDropdown() {
    return Consumer(
      builder: (context, ref, _) {
        final typesAsync = ref.watch(researchTypesProvider);
        return typesAsync.when(
          data: (types) {
            if (types.isEmpty) return const Text('No research types available');
            return NeumorphSelect<String>(
              key: ValueKey('type-$_researchType'),
              initialValue: _researchType,
              items: types
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setState(() => _researchType = v),
              validator: (v) => v == null ? 'Select a research type' : null,
              hintText: 'Select research type',
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Research types could not be loaded.',
            ),
            onRetry: () => ref.invalidate(researchTypesProvider),
          ),
        );
      },
    );
  }

  Widget _adviserField() {
    return Consumer(
      builder: (context, ref, _) {
        final advisersAsync = ref.watch(advisersProvider);
        return advisersAsync.when(
          data: (advisers) {
            Adviser? selected;
            for (final adviser in advisers) {
              if (_adviser != null && adviser.id == _adviser!.id) {
                selected = adviser;
                break;
              }
            }
            return AdviserField(
              name: selected?.fullName,
              subtitle: selected == null
                  ? 'Required on every record'
                  : 'Advises ${selected.thesisCount} '
                        '${selected.thesisCount == 1 ? 'study' : 'studies'}',
              onTap: () => _openAdviserDialog(advisers),
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Advisers could not be loaded.',
            ),
            onRetry: () => ref.invalidate(advisersProvider),
          ),
        );
      },
    );
  }

  Future<void> _openAdviserDialog(List<Adviser> advisers) async {
    final result = await showSelectionDialog(
      context,
      title: 'Select adviser',
      subtitle: 'One adviser for this record',
      searchHint: 'Search advisers',
      options: [
        for (final adviser in advisers)
          SelectionOption(
            id: adviser.id,
            label: adviser.fullName,
            subtitle:
                'Advises ${adviser.thesisCount} '
                '${adviser.thesisCount == 1 ? 'study' : 'studies'}',
          ),
      ],
      selected: {if (_adviser != null) _adviser!.id},
      multiSelect: false,
      maxWidth: 520,
      height: 580,
      applyNoun: 'adviser',
      emptyTitle: 'No adviser matches',
    );
    if (result == null || result.isEmpty || !mounted) return;
    final id = result.first;
    for (final adviser in advisers) {
      if (adviser.id == id) {
        setState(() => _adviser = adviser);
        return;
      }
    }
  }

  Widget _categoriesField() {
    return Consumer(
      builder: (context, ref, _) {
        final categoriesAsync = ref.watch(categoriesProvider);
        return categoriesAsync.when(
          data: (categories) {
            final byId = {for (final c in categories) c.id: c};
            final selected = [
              for (final id in _categoryIds)
                if (byId[id] != null) byId[id]!.name,
            ];
            return SelectionField(
              values: selected,
              emptyLabel: 'Choose categories',
              icon: Icons.category_outlined,
              onTap: () => _openCategoryDialog(categories),
              onRemove: (name) => setState(
                () => _categoryIds.removeWhere((id) => byId[id]?.name == name),
              ),
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Categories could not be loaded.',
            ),
            onRetry: () => ref.invalidate(categoriesProvider),
          ),
        );
      },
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

  Future<void> _addAuthor() async {
    final author = await showNewAuthorDialog(context);
    if (author == null || !mounted) return;
    // Select the new (or reused) author immediately: the reason the librarian
    // opened the dialog is that this study needs them.
    setState(() => _authorIds.add(author.id));
  }

  Widget _authorsField() {
    return Consumer(
      builder: (context, ref, _) {
        final authorsAsync = ref.watch(authorsProvider);
        return authorsAsync.when(
          data: (authors) {
            final byId = {for (final a in authors) a.id: a};
            final selected = [
              for (final id in _authorIds)
                if (byId[id] != null) byId[id]!.fullName,
            ];
            return SelectionField(
              values: selected,
              emptyLabel: 'Search or select authors',
              subtitle: 'Filter by program',
              icon: Icons.people_outline,
              onTap: () => _openAuthorDialog(authors),
              onRemove: (name) => setState(
                () =>
                    _authorIds.removeWhere((id) => byId[id]?.fullName == name),
              ),
            );
          },
          loading: _formLoading,
          error: (err, _) => InlineRetry(
            message: userFacingError(
              err,
              fallback: 'Authors could not be loaded.',
            ),
            onRetry: () => ref.invalidate(authorsProvider),
          ),
        );
      },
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
}
