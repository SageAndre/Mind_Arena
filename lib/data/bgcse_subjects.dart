import '../core/models.dart';

// BGCSE subjects (Botswana Examinations Council), in display order. The same
// rows are seeded into the `subjects` table by supabase/schema.sql.

class BgcseSubject {
  const BgcseSubject(this.id, this.name);

  final String id;
  final String name;

  /// The in-app subject with practice questions, if any yet.
  Subject? get practice {
    for (final s in Subject.values) {
      if (s.bgcseId == id) return s;
    }
    return null;
  }
}

const bgcseSubjects = <BgcseSubject>[
  BgcseSubject('mathematics', 'Mathematics'),
  BgcseSubject('english', 'English'),
  BgcseSubject('setswana', 'Setswana'),
  BgcseSubject('science_single', 'Science Single Award'),
  BgcseSubject('science_double', 'Science Double Award'),
  BgcseSubject('chemistry', 'Chemistry'),
  BgcseSubject('physics', 'Physics'),
  BgcseSubject('biology', 'Biology'),
  BgcseSubject('human_social_biology', 'Human & Social Biology'),
  BgcseSubject('history', 'History'),
  BgcseSubject('geography', 'Geography'),
  BgcseSubject('social_studies', 'Social Studies'),
  BgcseSubject('hospitality_tourism', 'Hospitality & Tourism Studies'),
  BgcseSubject('animal_production', 'Animal Production'),
  BgcseSubject('field_crop_production', 'Field Crop Production'),
  BgcseSubject('horticulture', 'Horticulture'),
  BgcseSubject('development_studies', 'Development Studies'),
  BgcseSubject('literature_english', 'Literature in English'),
  BgcseSubject('religious_education', 'Religious Education'),
  BgcseSubject('design_technology', 'Design & Technology'),
  BgcseSubject('computer_studies', 'Computer Studies'),
  BgcseSubject('commerce', 'Commerce'),
  BgcseSubject('agriculture', 'Agriculture'),
  BgcseSubject('food_nutrition', 'Food & Nutrition'),
  BgcseSubject('fashion_fabric', 'Fashion & Fabric'),
  BgcseSubject('home_management', 'Home Management'),
  BgcseSubject('accounting', 'Accounting'),
  BgcseSubject('business_studies', 'Business Studies'),
  BgcseSubject('physical_education', 'Physical Education'),
  BgcseSubject('music', 'Music'),
];

BgcseSubject? bgcseSubjectById(String id) {
  for (final s in bgcseSubjects) {
    if (s.id == id) return s;
  }
  return null;
}
