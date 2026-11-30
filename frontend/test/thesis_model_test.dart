import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/thesis.dart';

/// The detail payload is the only one that selects the approval trail, so the
/// model must carry it and still tolerate list rows that omit it.
void main() {
  Map<String, dynamic> baseJson() => {
    'id': 32,
    'title': 'Edge-Driven Crop Disease Detection',
    'abstract': 'Abstract.',
    'research_type': 'Thesis',
    'status': 'approved',
    'program_id': 2,
    'academic_year_id': 1,
    'created_at': '2026-11-06T10:00:00',
    'updated_at': '2026-11-06T10:00:00',
  };

  test('parses the approval trail and review notes', () {
    final thesis = Thesis.fromJson({
      ...baseJson(),
      'approved_by': 5,
      'approved_by_name': 'admin1',
      'approved_at': '2026-11-07T00:53:13.875080',
      'review_notes': 'Tighten the methodology.',
    });

    expect(thesis.status, 'approved');
    expect(thesis.approvedBy, 5);
    expect(thesis.approvedByName, 'admin1');
    expect(thesis.approvedAt, DateTime.parse('2026-11-07T00:53:13.875080'));
    expect(thesis.reviewNotes, 'Tighten the methodology.');
  });

  test('parses the review history, newest first', () {
    final thesis = Thesis.fromJson({
      ...baseJson(),
      'review_notes': 'Tighten the methodology.',
      'reviews': [
        {
          'id': 3,
          'decision': 'draft',
          'notes': 'Tighten the methodology.',
          'reviewer_id': 5,
          'reviewer_name': 'admin1',
          'created_at': '2026-11-07T01:00:00',
        },
        {
          'id': 2,
          'decision': 'approved',
          'notes': null,
          'reviewer_id': 5,
          'reviewer_name': 'admin1',
          'created_at': '2026-11-06T12:00:00',
        },
      ],
    });

    final reviews = thesis.reviews!;
    expect(reviews, hasLength(2));
    expect(reviews.first.decision, 'draft');
    expect(reviews.first.notes, 'Tighten the methodology.');
    expect(reviews.first.reviewerName, 'admin1');
    expect(reviews.first.createdAt, DateTime.parse('2026-11-07T01:00:00'));
    expect(reviews.last.notes, isNull);
  });

  test('list rows without the approval columns parse to nulls', () {
    final thesis = Thesis.fromJson(baseJson());

    expect(thesis.approvedBy, isNull);
    expect(thesis.approvedByName, isNull);
    expect(thesis.approvedAt, isNull);
    expect(thesis.reviewNotes, isNull);
    expect(thesis.reviews, isNull);
    // A payload that predates the retention columns is deletable-as-before.
    expect(thesis.retained, isFalse);
    expect(thesis.everPublished, isNull);
    expect(thesis.accessionNo, isNull);
  });

  test('parses the retention facts behind a withheld delete', () {
    final thesis = Thesis.fromJson({
      ...baseJson(),
      'ever_published': true,
      'accession_no': '0142',
      'retained': true,
    });

    expect(thesis.retained, isTrue);
    expect(thesis.everPublished, isTrue);
    expect(thesis.accessionNo, '0142');
  });

  test('names why a draft may or may not be deleted', () {
    expect(
      Thesis.fromJson({...baseJson(), 'status': 'draft'}).draftOrigin,
      'NEVER PUBLISHED',
    );
    expect(
      Thesis.fromJson({
        ...baseJson(),
        'status': 'draft',
        'retained': true,
        'ever_published': true,
      }).draftOrigin,
      'PUBLISHED BEFORE',
    );
    expect(
      Thesis.fromJson({
        ...baseJson(),
        'status': 'draft',
        'retained': true,
        'ever_published': false,
        'accession_no': '0142',
      }).draftOrigin,
      'ACCESSIONED',
    );
    // Non-drafts carry no origin note; the status chip says it.
    expect(Thesis.fromJson(baseJson()).draftOrigin, isNull);
  });

  test('parses the submitter and the resubmission timestamps', () {
    final thesis = Thesis.fromJson({
      ...baseJson(),
      'status': 'draft',
      'creator_name': 'demo_faculty',
      'last_returned_at': '2026-11-20T09:00:00',
      'resubmitted_at': '2026-11-20T10:00:00',
    });

    expect(thesis.creatorName, 'demo_faculty');
    expect(thesis.lastReturnedAt, DateTime.parse('2026-11-20T09:00:00'));
    expect(thesis.resubmittedAt, DateTime.parse('2026-11-20T10:00:00'));
  });

  test('a return note means returned until a later resubmission', () {
    Map<String, dynamic> returned() => {
      ...baseJson(),
      'status': 'draft',
      'review_notes': 'Tighten the methodology.',
      'last_returned_at': '2026-11-20T09:00:00',
      'last_decision': 'draft',
      'last_decision_at': '2026-11-20T09:00:00',
    };

    // Fresh return: still with the submitter.
    final waiting = Thesis.fromJson(returned());
    expect(waiting.isReturnedForRevision, isTrue);
    expect(waiting.isResubmitted, isFalse);

    // A save after the return flips it into the admin queue.
    final revised = Thesis.fromJson({
      ...returned(),
      'resubmitted_at': '2026-11-20T10:00:00',
    });
    expect(revised.isReturnedForRevision, isFalse);
    expect(revised.isResubmitted, isTrue);

    // A new return after that resubmission is not the old one.
    final returnedAgain = Thesis.fromJson({
      ...returned(),
      'last_returned_at': '2026-11-21T09:00:00',
      'last_decision_at': '2026-11-21T09:00:00',
      'resubmitted_at': '2026-11-20T10:00:00',
    });
    expect(returnedAgain.isReturnedForRevision, isTrue);
    expect(returnedAgain.isResubmitted, isFalse);

    // Approve, publish, archive, then restore to draft. The latest decision is
    // newer than the old return note, so the old resubmission is not live.
    final restored = Thesis.fromJson({
      ...returned(),
      'last_decision_at': '2026-11-25T09:00:00',
      'resubmitted_at': '2026-11-20T10:00:00',
    });
    expect(restored.isReturnedForRevision, isFalse);
    expect(restored.isResubmitted, isFalse);

    // A note left on a record that later left draft is history, not a state.
    final published = Thesis.fromJson({
      ...returned(),
      'status': 'published',
      'last_decision': 'published',
    });
    expect(published.isReturnedForRevision, isFalse);
    expect(published.isResubmitted, isFalse);
  });

  test('parses a removal tombstone from the audit payload', () {
    final removed = RemovedSubmission.fromJson({
      'id': 9,
      'action': 'thesis_purged',
      'thesis_id': 40,
      'title': 'Old Draft',
      'reason': 'Violated the deposit agreement.',
      'actor_name': 'admin1',
      'removed_at': '2026-11-29T12:00:00',
    });

    expect(removed.wasPurged, isTrue);
    expect(removed.title, 'Old Draft');
    expect(removed.actorName, 'admin1');
    expect(removed.reason, 'Violated the deposit agreement.');
    expect(removed.removedAt, DateTime.parse('2026-11-29T12:00:00'));
  });
}
