import '../core/models.dart';

// Subjects examined by the Botswana Examinations Council, in display order.
// The BEC is running the BGCSE and the new BSSE side by side, so each subject
// carries its curriculum and syllabus code: "Accounting" exists in both, with
// different syllabi. The same rows are seeded into the `subjects` table by
// supabase/schema.sql; topics link to subjects by [ExamSubject.code].

enum Curriculum {
  bgcse('BGCSE'),
  bsse('BSSE');

  const Curriculum(this.label);
  final String label;
}

class ExamSubject {
  const ExamSubject(this.id, this.name, this.code, this.curriculum);

  /// Stored in player profiles; never changes once shipped.
  final String id;
  final String name;

  /// BEC syllabus code, e.g. `0563`.
  final String code;
  final Curriculum curriculum;

  /// The name, with the curriculum added for BSSE subjects so that both
  /// Accounting and English read unambiguously outside the sign-up groups.
  String get label =>
      curriculum == Curriculum.bsse ? '$name (${curriculum.label})' : name;

  /// The in-app subject with practice questions, if any yet.
  Subject? get practice {
    for (final s in Subject.values) {
      if (s.bgcseId == id) return s;
    }
    return null;
  }
}

const _g = Curriculum.bgcse;
const _b = Curriculum.bsse;

const examSubjects = <ExamSubject>[
  ExamSubject('mathematics', 'Mathematics', '0563', _g),
  ExamSubject('english', 'English Language', '0561', _g),
  ExamSubject('setswana', 'Setswana', '0562', _g),
  ExamSubject('science_single', 'Science Single Award', '0568', _g),
  ExamSubject('science_double', 'Science Double Award', '0569', _g),
  ExamSubject('chemistry', 'Chemistry', '0570', _g),
  ExamSubject('physics', 'Physics', '0571', _g),
  ExamSubject('biology', 'Biology', '0572', _g),
  ExamSubject('human_social_biology', 'Human & Social Biology', '0573', _g),
  ExamSubject('history', 'History', '0583', _g),
  ExamSubject('geography', 'Geography', '0584', _g),
  ExamSubject('social_studies', 'Social Studies', '0585', _g),
  ExamSubject('development_studies', 'Development Studies', '0586', _g),
  ExamSubject('literature_english', 'Literature in English', '0587', _g),
  ExamSubject('religious_education', 'Religious Education', '0588', _g),
  ExamSubject('design_technology', 'Design & Technology', '0595', _g),
  ExamSubject('computer_studies', 'Computer Studies', '0597', _g),
  ExamSubject('commerce', 'Commerce', '0598', _g),
  ExamSubject('agriculture', 'Agriculture', '0599', _g),
  ExamSubject('food_nutrition', 'Food & Nutrition', '0611', _g),
  ExamSubject('fashion_fabric', 'Fashion & Fabrics', '0612', _g),
  ExamSubject('home_management', 'Home Management', '0613', _g),
  ExamSubject('accounting', 'Accounting', '0614', _g),
  ExamSubject('business_studies', 'Business Studies', '0615', _g),
  ExamSubject('physical_education', 'Physical Education', '0616', _g),
  ExamSubject('music', 'Music', '0617', _g),
  ExamSubject('english_bsse', 'English Language', '1234', _b),
  ExamSubject(
    'hospitality_tourism',
    'Hospitality & Tourism Studies',
    '1254',
    _b,
  ),
  ExamSubject('animal_production', 'Animal Production', '1255', _b),
  ExamSubject('field_crop_production', 'Field Crop Production', '1256', _b),
  ExamSubject('horticulture', 'Horticulture', '1257', _b),
  ExamSubject('food_studies', 'Food Studies', '1262', _b),
  ExamSubject(
    'textiles_clothing_design',
    'Textiles and Clothing Design',
    '1263',
    _b,
  ),
  ExamSubject(
    'innovative_design_aesthetics',
    'Innovative Design Aesthetics',
    '1264',
    _b,
  ),
  ExamSubject('entrepreneurship', 'Entrepreneurship', '1441', _b),
  ExamSubject('accounting_bsse', 'Accounting', '1442', _b),
  ExamSubject('economics', 'Economics', '1443', _b),
  ExamSubject('agricultural_science', 'Agricultural Science', '1517', _b),
];

/// The practice subjects for the exam subjects a student chose ([ids]), in
/// their order and without repeats. Subjects with no questions yet are left
/// out.
List<Subject> practiceSubjectsFor(Iterable<String> ids) => [
  ...{for (final id in ids) ?examSubjectById(id)?.practice},
];

/// All practice subjects, the student's own ([ids]) first.
List<Subject> subjectsMineFirst(Iterable<String> ids) {
  final mine = practiceSubjectsFor(ids);
  return [...mine, ...Subject.values.where((s) => !mine.contains(s))];
}

ExamSubject? examSubjectById(String id) {
  for (final s in examSubjects) {
    if (s.id == id) return s;
  }
  return null;
}

ExamSubject? examSubjectByCode(String code) {
  for (final s in examSubjects) {
    if (s.code == code) return s;
  }
  return null;
}
