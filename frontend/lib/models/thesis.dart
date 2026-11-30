// Data models matching the database schema exactly

/// Parses an ISO-8601 timestamp from the API, tolerating missing values so a
/// partial row from the database never breaks a screen.
DateTime _parseDate(dynamic value) =>
    DateTime.tryParse((value as String?) ?? '') ??
    DateTime.fromMillisecondsSinceEpoch(0);

/// CEIT Program model
class Program {
  final int id;
  final String code;
  final String name;
  final String? college;

  /// How many studies reference this program. Supplied by `/api/programs`;
  /// the admin screen uses it to mark in-use rows before a destructive click.
  final int thesisCount;
  final DateTime createdAt;

  const Program({
    required this.id,
    required this.code,
    required this.name,
    this.college,
    this.thesisCount = 0,
    required this.createdAt,
  });

  factory Program.fromJson(Map<String, dynamic> json) => Program(
    id: json['id'] as int,
    code: json['code'] as String,
    name: json['name'] as String,
    college: (json['college'] ?? json['description']) as String?,
    thesisCount: (json['thesis_count'] as num?)?.toInt() ?? 0,
    createdAt: _parseDate(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'college': college,
    'thesis_count': thesisCount,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Academic Year model
class AcademicYear {
  final int id;
  final String label;
  final int startYear;
  final int endYear;
  final bool isActive;

  /// Studies filed under this year. See [Program.thesisCount].
  final int thesisCount;
  final DateTime createdAt;

  const AcademicYear({
    required this.id,
    required this.label,
    required this.startYear,
    required this.endYear,
    required this.isActive,
    this.thesisCount = 0,
    required this.createdAt,
  });

  factory AcademicYear.fromJson(Map<String, dynamic> json) => AcademicYear(
    id: json['id'] as int,
    // The API exposes the label as "label" on /api/academic-years and as
    // "name" when nested inside a thesis payload.
    label: (json['label'] ?? json['name'] ?? '') as String,
    startYear: json['start_year'] as int,
    endYear: json['end_year'] as int,
    isActive: json['is_active'] as bool? ?? false,
    thesisCount: (json['thesis_count'] as num?)?.toInt() ?? 0,
    createdAt: _parseDate(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'start_year': startYear,
    'end_year': endYear,
    'is_active': isActive,
    'thesis_count': thesisCount,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Author model
class Author {
  final int id;
  final String firstName;
  final String? middleName;
  final String lastName;
  final String? email;
  final String? studentId;
  final DateTime createdAt;

  /// Program codes derived from the studies this author is credited on, plus
  /// how many studies that is. Read-only hints for the selection dialog: the
  /// `authors` table has no program column, and the filter must match the
  /// repository's own grouping.
  final List<String> programs;
  final int thesisCount;

  const Author({
    required this.id,
    required this.firstName,
    this.middleName,
    required this.lastName,
    this.email,
    this.studentId,
    required this.createdAt,
    this.programs = const [],
    this.thesisCount = 0,
  });

  String get fullName {
    final parts = <String>[firstName];
    if (middleName != null && middleName!.isNotEmpty) {
      parts.add(middleName!);
    }
    parts.add(lastName);
    return parts.join(' ');
  }

  factory Author.fromJson(Map<String, dynamic> json) => Author(
    id: json['id'] as int,
    firstName: json['first_name'] as String,
    middleName: json['middle_name'] as String?,
    lastName: json['last_name'] as String,
    email: json['email'] as String?,
    studentId: json['student_id'] as String?,
    createdAt: _parseDate(json['created_at']),
    programs:
        (json['programs'] as List<dynamic>?)
            ?.map((p) => p as String)
            .toList(growable: false) ??
        const <String>[],
    thesisCount: (json['thesis_count'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'first_name': firstName,
    'middle_name': middleName,
    'last_name': lastName,
    'email': email,
    'student_id': studentId,
    'created_at': createdAt.toIso8601String(),
    'programs': programs,
    'thesis_count': thesisCount,
  };
}

/// Adviser model
class Adviser {
  final int id;
  final String firstName;
  final String? middleName;
  final String lastName;
  final String? email;
  final String? designation;
  final DateTime createdAt;

  /// Studies that name this adviser. The list endpoint supplies it so the
  /// admin screen can show the same "in use" gate the delete route enforces.
  final int thesisCount;

  const Adviser({
    required this.id,
    required this.firstName,
    this.middleName,
    required this.lastName,
    this.email,
    this.designation,
    required this.createdAt,
    this.thesisCount = 0,
  });

  String get fullName {
    final parts = <String>[firstName];
    if (middleName != null && middleName!.isNotEmpty) {
      parts.add(middleName!);
    }
    parts.add(lastName);
    return parts.join(' ');
  }

  factory Adviser.fromJson(Map<String, dynamic> json) => Adviser(
    id: json['id'] as int,
    firstName: json['first_name'] as String,
    middleName: json['middle_name'] as String?,
    lastName: json['last_name'] as String,
    email: json['email'] as String?,
    designation: json['designation'] as String?,
    createdAt: _parseDate(json['created_at']),
    thesisCount: (json['thesis_count'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'first_name': firstName,
    'middle_name': middleName,
    'last_name': lastName,
    'email': email,
    'designation': designation,
    'created_at': createdAt.toIso8601String(),
    'thesis_count': thesisCount,
  };
}

/// Category model
class Category {
  final int id;
  final String name;
  final String? description;

  /// Studies tagged with this category. See [Program.thesisCount].
  final int thesisCount;
  final DateTime createdAt;

  const Category({
    required this.id,
    required this.name,
    this.description,
    this.thesisCount = 0,
    required this.createdAt,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    thesisCount: (json['thesis_count'] as num?)?.toInt() ?? 0,
    createdAt: _parseDate(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'thesis_count': thesisCount,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Keyword model
class Keyword {
  final int id;
  final String term;
  final DateTime createdAt;

  const Keyword({
    required this.id,
    required this.term,
    required this.createdAt,
  });

  factory Keyword.fromJson(Map<String, dynamic> json) => Keyword(
    id: json['id'] as int,
    term: json['term'] as String,
    createdAt: _parseDate(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'term': term,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Thesis File model
class ThesisFile {
  final int id;
  final int thesisId;
  final String filename;
  final String originalFilename;
  final String fileType;
  final int? fileSizeBytes;
  final DateTime uploadedAt;

  const ThesisFile({
    required this.id,
    required this.thesisId,
    required this.filename,
    required this.originalFilename,
    required this.fileType,
    this.fileSizeBytes,
    required this.uploadedAt,
  });

  factory ThesisFile.fromJson(Map<String, dynamic> json) => ThesisFile(
    id: json['id'] as int,
    thesisId: json['thesis_id'] as int,
    filename: json['filename'] as String,
    originalFilename: json['original_filename'] as String,
    fileType: json['file_type'] as String,
    fileSizeBytes: json['file_size_bytes'] as int?,
    uploadedAt: DateTime.parse(json['uploaded_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'thesis_id': thesisId,
    'filename': filename,
    'original_filename': originalFilename,
    'file_type': fileType,
    'file_size_bytes': fileSizeBytes,
    'uploaded_at': uploadedAt.toIso8601String(),
  };
}

/// Thesis Embedding model
class ThesisEmbedding {
  final int id;
  final int thesisId;
  final String chunkText;
  final List<double> embedding;
  final String modelName;
  final DateTime createdAt;

  const ThesisEmbedding({
    required this.id,
    required this.thesisId,
    required this.chunkText,
    required this.embedding,
    required this.modelName,
    required this.createdAt,
  });

  factory ThesisEmbedding.fromJson(Map<String, dynamic> json) =>
      ThesisEmbedding(
        id: json['id'] as int,
        thesisId: json['thesis_id'] as int,
        chunkText: json['chunk_text'] as String,
        embedding: (json['embedding'] as List).cast<double>(),
        modelName: json['model_name'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'thesis_id': thesisId,
    'chunk_text': chunkText,
    'embedding': embedding,
    'model_name': modelName,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Search Log model
class SearchLog {
  final int id;
  final int? userId;
  final String queryText;
  final int resultsCount;
  final DateTime searchedAt;

  const SearchLog({
    required this.id,
    this.userId,
    required this.queryText,
    required this.resultsCount,
    required this.searchedAt,
  });

  factory SearchLog.fromJson(Map<String, dynamic> json) => SearchLog(
    id: json['id'] as int,
    userId: json['user_id'] as int?,
    queryText: json['query_text'] as String,
    resultsCount: json['results_count'] as int,
    searchedAt: DateTime.parse(json['searched_at'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'query_text': queryText,
    'results_count': resultsCount,
    'searched_at': searchedAt.toIso8601String(),
  };
}

/// Recommendation Log model
class RecommendationLog {
  final int id;
  final int? userId;
  final int thesisId;
  final int sourceThesisId;
  final String sourceType;
  final double? similarityScore;
  final DateTime recommendedAt;

  const RecommendationLog({
    required this.id,
    this.userId,
    required this.thesisId,
    required this.sourceThesisId,
    required this.sourceType,
    this.similarityScore,
    required this.recommendedAt,
  });

  factory RecommendationLog.fromJson(Map<String, dynamic> json) =>
      RecommendationLog(
        id: json['id'] as int,
        userId: json['user_id'] as int?,
        thesisId: json['thesis_id'] as int,
        sourceThesisId: json['source_thesis_id'] as int,
        sourceType: json['source_type'] as String,
        similarityScore: (json['similarity_score'] as num?)?.toDouble(),
        recommendedAt: DateTime.parse(json['recommended_at'] as String),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'thesis_id': thesisId,
    'source_thesis_id': sourceThesisId,
    'source_type': sourceType,
    'similarity_score': similarityScore,
    'recommended_at': recommendedAt.toIso8601String(),
  };
}

/// User model
class User {
  final int id;
  final String username;
  final String email;
  final String passwordHash;
  final String role; // 'student' | 'faculty' | 'admin'
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// For a faculty account, the adviser row that will be recorded on the
  /// studies they submit. `/api/auth/me` supplies it; a student or admin has
  /// neither.
  final int? adviserId;
  final String? adviserName;

  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.passwordHash,
    required this.role,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.adviserId,
    this.adviserName,
  });

  /// Builds the signed-in account from `GET /api/auth/me`.
  factory User.fromMe(Map<String, dynamic> json) {
    final adviser = json['adviser'] as Map<String, dynamic>?;
    return User(
      id: json['id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
      passwordHash: '',
      role: json['role'] as String,
      isActive: json['is_active'] as bool? ?? true,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.now(),
      adviserId: (adviser?['id'] as num?)?.toInt(),
      adviserName: adviser?['name'] as String?,
    );
  }

  factory User.fromJson(Map<String, dynamic> json) {
    final created = _parseDate(json['created_at']);
    return User(
      id: json['id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
      // /api/users never exposes the password hash.
      passwordHash: json['password_hash'] as String? ?? '',
      role: json['role'] as String,
      isActive: json['is_active'] as bool? ?? false,
      createdAt: created,
      updatedAt: json['updated_at'] == null
          ? created
          : _parseDate(json['updated_at']),
      adviserId: json['adviser_id'] as int?,
      adviserName: json['adviser_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'email': email,
    'password_hash': passwordHash,
    'role': role,
    'is_active': isActive,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    if (adviserId != null) 'adviser_id': adviserId,
    if (adviserName != null) 'adviser_name': adviserName,
  };
}

/// One decision in a thesis's review trail.
class ThesisReview {
  final int id;
  final String decision; // 'draft' | 'approved' | 'published' | 'archived'
  final String? notes;
  final int? reviewerId;
  final String? reviewerName;
  final DateTime createdAt;

  const ThesisReview({
    required this.id,
    required this.decision,
    this.notes,
    this.reviewerId,
    this.reviewerName,
    required this.createdAt,
  });

  factory ThesisReview.fromJson(Map<String, dynamic> json) => ThesisReview(
    id: json['id'] as int,
    decision: json['decision'] as String? ?? '',
    notes: json['notes'] as String?,
    reviewerId: json['reviewer_id'] as int?,
    reviewerName: json['reviewer_name'] as String?,
    createdAt: _parseDate(json['created_at']),
  );
}

/// A removed submission, reconstructed from the audit tombstone. The thesis
/// row is gone, so this is the only record the submitter can be shown.
class RemovedSubmission {
  final int auditId;
  final int? thesisId;
  final String title;
  final String action; // 'thesis_purged' | 'thesis_deleted'
  final String? reason;
  final String? actorName;
  final DateTime? removedAt;

  const RemovedSubmission({
    required this.auditId,
    this.thesisId,
    required this.title,
    required this.action,
    this.reason,
    this.actorName,
    this.removedAt,
  });

  bool get wasPurged => action == 'thesis_purged';

  factory RemovedSubmission.fromJson(Map<String, dynamic> json) =>
      RemovedSubmission(
        auditId: json['id'] as int,
        thesisId: json['thesis_id'] as int?,
        title: json['title'] as String? ?? 'A submission',
        action: json['action'] as String? ?? '',
        reason: json['reason'] as String?,
        actorName: json['actor_name'] as String?,
        removedAt: json['removed_at'] != null
            ? DateTime.tryParse(json['removed_at'] as String)
            : null,
      );
}

/// Main Thesis model with relations
class Thesis {
  final int id;
  final String title;
  final String abstract;
  final String researchType; // 'Thesis' | 'Capstone'
  final String status; // 'draft' | 'approved' | 'published' | 'archived'
  final int programId;
  final int academicYearId;
  final int? creatorId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? publishedAt;
  final String? pdfUrl;

  /// Approval trail. Only the detail payload selects these columns, so list
  /// rows leave them null. `approved` is an internal review state — this trail
  /// is how the UI explains who released a study and when.
  final int? approvedBy;
  final String? approvedByName;
  final DateTime? approvedAt;

  /// Admin feedback recorded when an approved study is returned to draft.
  final String? reviewNotes;

  /// The account that filed the record. Authors name the people behind the
  /// study; this names whose submission is in the admin queue.
  final String? creatorName;

  /// When the newest return-with-notes review landed.
  final DateTime? lastReturnedAt;

  /// When the submitter last saved after a return. Written as an audit event,
  /// so it survives a re-return and is not confused with a plain edit.
  final DateTime? resubmittedAt;

  /// The newest lifecycle decision. A stale note left on a record that was
  /// later archived or published must not read as a live return.
  final String? lastDecision;

  /// When that newest decision landed. If it is later than the newest return
  /// note, the current draft came from a restore, not from a return.
  final DateTime? lastDecisionAt;

  /// The current draft really is the latest return, not an old note left on a
  /// record that was approved, published, archived, and restored since.
  bool get _draftCameBack {
    if (status != 'draft') return false;
    // Null means an older payload that predates the decision fields; keep the
    // note visible rather than silently dropping it.
    if (lastDecision != null && lastDecision != 'draft') return false;
    if ((reviewNotes ?? '').trim().isEmpty) return false;
    if (lastReturnedAt == null) return false;
    if (lastDecisionAt != null && lastDecisionAt!.isAfter(lastReturnedAt!)) {
      return false;
    }
    return true;
  }

  /// The record is back with the submitter and still needs work.
  bool get isReturnedForRevision {
    if (!_draftCameBack) return false;
    if (resubmittedAt == null) return true;
    return !resubmittedAt!.isAfter(lastReturnedAt!);
  }

  /// The submitter has saved since the last return; the queue has new work.
  bool get isResubmitted {
    if (!_draftCameBack) return false;
    return resubmittedAt != null && resubmittedAt!.isAfter(lastReturnedAt!);
  }

  /// True when the record must be kept: it was published at least once, or it
  /// carries a library accession number. The server refuses a normal delete,
  /// so the UI never offers one; archive or the audited purge remain.
  final bool retained;
  final bool? everPublished;
  final String? accessionNo;

  /// Why this draft may or may not be deleted, or null when it is not a
  /// draft. Never-published drafts are the only deletable ones.
  String? get draftOrigin {
    if (status != 'draft') return null;
    if (everPublished == true) return 'PUBLISHED BEFORE';
    if (retained) return 'ACCESSIONED';
    return 'NEVER PUBLISHED';
  }

  /// Every lifecycle decision, newest first. The detail payload carries this;
  /// list rows leave it null.
  final List<ThesisReview>? reviews;

  // Relations (optional, loaded when needed)
  final Program? program;
  final AcademicYear? academicYear;
  final List<Author>? authors;
  final List<Adviser>? advisers;
  final List<Category>? categories;
  final List<Keyword>? keywords;
  final ThesisFile? file;
  final ThesisEmbedding? embedding;

  const Thesis({
    required this.id,
    required this.title,
    required this.abstract,
    required this.researchType,
    required this.status,
    required this.programId,
    required this.academicYearId,
    this.creatorId,
    required this.createdAt,
    required this.updatedAt,
    this.publishedAt,
    this.pdfUrl,
    this.approvedBy,
    this.approvedByName,
    this.approvedAt,
    this.reviewNotes,
    this.creatorName,
    this.lastReturnedAt,
    this.resubmittedAt,
    this.lastDecision,
    this.lastDecisionAt,
    this.retained = false,
    this.everPublished,
    this.accessionNo,
    this.reviews,
    this.program,
    this.academicYear,
    this.authors,
    this.advisers,
    this.categories,
    this.keywords,
    this.file,
    this.embedding,
  });

  factory Thesis.fromJson(Map<String, dynamic> json) => Thesis(
    id: json['id'] as int,
    title: json['title'] as String,
    abstract: json['abstract'] as String? ?? '',
    researchType: json['research_type'] as String? ?? '',
    status: json['status'] as String? ?? '',
    programId: json['program_id'] as int,
    academicYearId: json['academic_year_id'] as int,
    creatorId: json['creator_id'] as int?,
    createdAt: _parseDate(json['created_at']),
    updatedAt: _parseDate(json['updated_at']),
    publishedAt: json['published_at'] != null
        ? DateTime.parse(json['published_at'] as String)
        : null,
    program: json['program'] != null
        ? Program.fromJson(json['program'] as Map<String, dynamic>)
        : null,
    academicYear: json['academic_year'] != null
        ? AcademicYear.fromJson(json['academic_year'] as Map<String, dynamic>)
        : null,
    authors: (json['authors'] as List?)
        ?.map((e) => Author.fromJson(e as Map<String, dynamic>))
        .toList(),
    advisers: (json['advisers'] as List?)
        ?.map((e) => Adviser.fromJson(e as Map<String, dynamic>))
        .toList(),
    categories: (json['categories'] as List?)
        ?.map((e) => Category.fromJson(e as Map<String, dynamic>))
        .toList(),
    keywords: (json['keywords'] as List?)
        ?.map((e) => Keyword.fromJson(e as Map<String, dynamic>))
        .toList(),
    file: json['file'] != null
        ? ThesisFile.fromJson(json['file'] as Map<String, dynamic>)
        : null,
    embedding: json['embedding'] != null
        ? ThesisEmbedding.fromJson(json['embedding'] as Map<String, dynamic>)
        : null,
    pdfUrl: json['pdf_url'] as String?,
    approvedBy: json['approved_by'] as int?,
    approvedByName: json['approved_by_name'] as String?,
    approvedAt: json['approved_at'] != null
        ? DateTime.tryParse(json['approved_at'] as String)
        : null,
    reviewNotes: json['review_notes'] as String?,
    creatorName: json['creator_name'] as String?,
    lastReturnedAt: json['last_returned_at'] != null
        ? DateTime.tryParse(json['last_returned_at'] as String)
        : null,
    resubmittedAt: json['resubmitted_at'] != null
        ? DateTime.tryParse(json['resubmitted_at'] as String)
        : null,
    lastDecision: json['last_decision'] as String?,
    lastDecisionAt: json['last_decision_at'] != null
        ? DateTime.tryParse(json['last_decision_at'] as String)
        : null,
    retained: json['retained'] as bool? ?? false,
    everPublished: json['ever_published'] as bool?,
    accessionNo: json['accession_no'] as String?,
    reviews: (json['reviews'] as List?)
        ?.map((e) => ThesisReview.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'abstract': abstract,
    'research_type': researchType,
    'status': status,
    'program_id': programId,
    'academic_year_id': academicYearId,
    'creator_id': creatorId,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'published_at': publishedAt?.toIso8601String(),
    'program': program?.toJson(),
    'academic_year': academicYear?.toJson(),
    'authors': authors?.map((e) => e.toJson()).toList(),
    'advisers': advisers?.map((e) => e.toJson()).toList(),
    'categories': categories?.map((e) => e.toJson()).toList(),
    'keywords': keywords?.map((e) => e.toJson()).toList(),
    'file': file?.toJson(),
    'embedding': embedding?.toJson(),
  };

  /// Short description for cards (first 150 chars of abstract)
  String get shortDescription {
    if (abstract.length <= 150) return abstract;
    return '${abstract.substring(0, 150)}...';
  }

  /// Formatted authors string (empty when the database has no linked authors)
  String get authorsString {
    if (authors == null || authors!.isEmpty) return '';
    return authors!.map((a) => a.fullName).join(', ');
  }

  /// Formatted categories string
  String get categoriesString {
    if (categories == null || categories!.isEmpty) return '';
    return categories!.map((c) => c.name).join(', ');
  }

  /// Formatted keywords string (semicolon-separated, matching the form input)
  String get keywordsString {
    if (keywords == null || keywords!.isEmpty) return '';
    return keywords!.map((k) => k.term).join('; ');
  }
}
