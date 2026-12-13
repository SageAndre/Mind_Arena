import 'dart:math';

import '../core/models.dart';
import 'bec_questions.dart';

/// The questions built into the app: the hand-written starter set below,
/// then the syllabus questions generated from supabase/seed/questions.csv.
/// The same set is loaded into the database by supabase/questions.sql.
const List<Question> bundledQuestions = [...starterQuestions, ...becQuestions];

List<Question> _questionBank = bundledQuestions;

/// Every question the app can ask: the bundled set, with the changes
/// downloaded from the server applied (see `services/question_sync.dart`).
List<Question> get questionBank => _questionBank;

/// Replaces the questions in use. Called when downloaded questions are
/// loaded; pass [bundledQuestions] to go back to the built-in set.
void useQuestions(List<Question> questions) {
  _questionBank = List.unmodifiable(questions);
}

/// The original hand-written questions, each with a study tip.
const List<Question> starterQuestions = [
  // ---------------- Mathematics ----------------
  Question(
    id: 'm1',
    subject: Subject.math,
    topics: ['0563/1/1.1/fractions'],
    prompt: 'What is 15% of 80?',
    options: ['8', '12', '15', '20'],
    answerIndex: 1,
    explanation:
        '15% = 0.15, and 0.15 × 80 = 12. Another route: 10% of 80 is 8 '
        'and 5% is 4, so 15% is 8 + 4 = 12.',
    tip:
        'Break awkward percentages into 10%, 5% and 1% pieces you can do in '
        'your head.',
  ),
  Question(
    id: 'm2',
    subject: Subject.math,
    topics: ['0563/3/3.3/equations'],
    prompt: 'Solve for x: 3x + 7 = 22',
    options: ['x = 3', 'x = 5', 'x = 7', 'x = 9'],
    answerIndex: 1,
    explanation:
        'Subtract 7 from both sides: 3x = 15. Divide both sides by 3: '
        'x = 5.',
    tip:
        'Check by substituting back: 3(5) + 7 = 22 ✓. Substitution catches '
        'most algebra slips.',
  ),
  Question(
    id: 'm3',
    subject: Subject.math,
    topics: ['0563/4/4.1'],
    prompt: 'What is the sum of the interior angles of a triangle?',
    options: ['90°', '180°', '270°', '360°'],
    answerIndex: 1,
    explanation:
        'The interior angles of any triangle add up to 180°. For any '
        'polygon with n sides the total is (n − 2) × 180°.',
    tip:
        'Learn the general formula (n − 2) × 180° once instead of memorising '
        'each shape separately.',
  ),
  Question(
    id: 'm4',
    subject: Subject.math,
    topics: ['0563/1/1.1/types-of-numbers'],
    prompt: 'Which of these is a prime number?',
    options: ['21', '27', '29', '33'],
    answerIndex: 2,
    explanation:
        '29 has no factors other than 1 and itself. 21 = 3 × 7, '
        '27 = 3 × 9 and 33 = 3 × 11.',
    tip:
        'Digit-sum trick: if the digits add up to a multiple of 3, the number '
        'is divisible by 3 (2+1=3, 2+7=9, 3+3=6).',
  ),
  Question(
    id: 'm5',
    subject: Subject.math,
    topics: ['0563/2/2.1/perimeter'],
    prompt: 'A rectangle is 8 cm long and 5 cm wide. What is its perimeter?',
    options: ['13 cm', '26 cm', '40 cm', '80 cm'],
    answerIndex: 1,
    explanation:
        'Perimeter = 2 × (length + width) = 2 × (8 + 5) = 26 cm. '
        '40 cm² would be the area.',
    tip:
        'Perimeter is a length (cm); area is a square unit (cm²). Checking the '
        'units tells you which one the question wants.',
  ),
  Question(
    id: 'm6',
    subject: Subject.math,
    topics: ['0563/1/1.1/indices'],
    prompt: 'What is 2⁵?',
    options: ['10', '25', '32', '64'],
    answerIndex: 2,
    explanation:
        '2⁵ = 2 × 2 × 2 × 2 × 2 = 32. A common mistake is to compute '
        '2 × 5 = 10.',
    tip:
        'An exponent means repeated multiplication, not multiplication by the '
        'exponent.',
  ),

  // ---------------- Science ----------------
  Question(
    id: 's1',
    subject: Subject.science,
    topics: [
      '0569/biology/13/nutrition',
      '0568/biology/13/nutrition',
      '0572/3/3.3',
    ],
    prompt: 'Which gas do plants take in for photosynthesis?',
    options: ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'],
    answerIndex: 2,
    explanation:
        'Plants absorb carbon dioxide and water and, using light '
        'energy, make glucose and release oxygen.',
    tip:
        'Write the word equation: carbon dioxide + water → glucose + oxygen. '
        'Inputs and outputs are easy to swap under pressure.',
  ),
  Question(
    id: 's2',
    subject: Subject.science,
    topics: [
      '0569/chemistry/6/periodic-table',
      '0568/chemistry/6/periodic-table',
      '0570/1/1.3',
    ],
    prompt: 'What is the chemical symbol for sodium?',
    options: ['S', 'So', 'Na', 'Sd'],
    answerIndex: 2,
    explanation: 'Sodium\'s symbol, Na, comes from its Latin name, natrium.',
    tip:
        'Make a short list of the "odd" symbols (Na, K, Fe, Cu, Ag, Au, Pb) '
        'and review it. These are the ones that get tested.',
  ),
  Question(
    id: 's3',
    subject: Subject.science,
    topics: [
      '0569/biology/13/transport-and-circulation',
      '0568/biology/13/transport-and-circulation',
      '0572/2/2.3',
      '0573/5/circulation-of-blood',
    ],
    prompt: 'Which organ pumps blood around the human body?',
    options: ['Lungs', 'Heart', 'Liver', 'Kidneys'],
    answerIndex: 1,
    explanation:
        'The heart is a muscular pump. The lungs exchange gases, the '
        'liver processes nutrients and the kidneys filter blood.',
    tip:
        'Learn each organ together with its function. Questions usually give '
        'you the function and ask for the organ.',
  ),
  Question(
    id: 's4',
    subject: Subject.science,
    topics: ['0569/physics/1/forces', '0568/physics/1/forces', '0571/1/1.5'],
    prompt: 'What is the unit of force?',
    options: ['Joule', 'Watt', 'Newton', 'Pascal'],
    answerIndex: 2,
    explanation:
        'Force is measured in newtons (N). Joules measure energy, '
        'watts measure power and pascals measure pressure.',
    tip:
        'Make a quantity, unit, symbol table. Units are free marks once '
        'memorised.',
  ),
  Question(
    id: 's5',
    subject: Subject.science,
    topics: ['0569/physics/2/melting-and-boiling', '0571/2/2.5'],
    prompt: 'Water boils at what temperature at sea level?',
    options: ['50 °C', '90 °C', '100 °C', '120 °C'],
    answerIndex: 2,
    explanation:
        'At standard sea-level pressure, pure water boils at 100 °C. '
        'At high altitude the air pressure is lower, so water boils at a lower '
        'temperature.',
    tip:
        'Watch for conditions such as "at sea level" or "pure" in a question. '
        'They are there for a reason.',
  ),
  Question(
    id: 's6',
    subject: Subject.science,
    topics: [
      '0569/biology/12/cell-processes-and-maintenance',
      '0568/biology/12/cell-processes-and-maintenance',
      '0572/1/1.1',
      '0573/1/cells-the-building-blocks-in-organisation',
    ],
    prompt: 'Which part of the cell contains genetic material?',
    options: ['Cell membrane', 'Nucleus', 'Cytoplasm', 'Cell wall'],
    answerIndex: 1,
    explanation:
        'The nucleus holds the cell\'s DNA and controls its '
        'activities.',
    tip:
        'Sketch and label a cell from memory, then check it. Drawing is a '
        'form of active recall.',
  ),

  // ---------------- English ----------------
  Question(
    id: 'e1',
    subject: Subject.english,
    topics: ['0561/writing/vocabulary', '1234/2/2.8'],
    prompt: 'Which word is a synonym of "rapid"?',
    options: ['Slow', 'Quick', 'Heavy', 'Quiet'],
    answerIndex: 1,
    explanation:
        'A synonym has the same or a similar meaning. "Rapid" means '
        'fast, so "quick" fits. "Slow" is its antonym.',
    tip:
        'Synonym = same; antonym = opposite. Distractors often include the '
        'antonym to catch rushed readers.',
  ),
  Question(
    id: 'e2',
    subject: Subject.english,
    topics: ['0561/writing/spelling-and-punctuation', '1234/2/2.8'],
    prompt: 'Choose the correct sentence.',
    options: [
      'Their going to the market.',
      'There going to the market.',
      'They\'re going to the market.',
      'Theyre going to the market.',
    ],
    answerIndex: 2,
    explanation:
        '"They\'re" is short for "they are". "Their" shows possession '
        'and "there" refers to a place.',
    tip:
        'Expand contractions to test them: "They are going…" makes sense, so '
        '"they\'re" is right.',
  ),
  Question(
    id: 'e3',
    subject: Subject.english,
    topics: ['0561/reading/critical-reading', '1234/2/2.5'],
    prompt: '"The wind whispered through the trees" is an example of…',
    options: ['Simile', 'Personification', 'Alliteration', 'Hyperbole'],
    answerIndex: 1,
    explanation:
        'Wind cannot literally whisper. Giving a non-human thing a '
        'human action is personification.',
    tip:
        'Simile uses "like" or "as"; personification gives human qualities; '
        'hyperbole exaggerates.',
  ),
  Question(
    id: 'e4',
    subject: Subject.english,
    topics: ['0561/writing/grammar-and-usage', '1234/2/2.8'],
    prompt: 'What is the plural of "child"?',
    options: ['Childs', 'Childes', 'Children', 'Childrens'],
    answerIndex: 2,
    explanation:
        '"Child" has an irregular plural: "children". "Childrens" is '
        'never correct.',
    tip:
        'Collect irregular plurals (child, mouse, tooth, foot, person) in one '
        'list and revise it.',
  ),
  Question(
    id: 'e5',
    subject: Subject.english,
    topics: ['0561/writing/grammar-and-usage', '1234/2/2.8'],
    prompt: 'Identify the verb: "The students quickly finished their exam."',
    options: ['students', 'quickly', 'finished', 'exam'],
    answerIndex: 2,
    explanation:
        '"Finished" is the action, so it is the verb. "Quickly" is an '
        'adverb describing how they finished.',
    tip: 'Ask "what did they do?" The answer is the verb.',
  ),
  Question(
    id: 'e6',
    subject: Subject.english,
    topics: ['0561/writing/spelling-and-punctuation', '1234/2/2.8'],
    prompt: 'Which punctuation mark ends a direct question?',
    options: ['Full stop', 'Comma', 'Question mark', 'Colon'],
    answerIndex: 2,
    explanation:
        'Direct questions end with a question mark. Indirect questions '
        '("She asked where I was") end with a full stop.',
    tip:
        'Direct versus indirect questions are a classic exam trap. Read the '
        'sentence aloud in your head.',
  ),

  // ---------------- Geography ----------------
  Question(
    id: 'g1',
    subject: Subject.geography,
    // Not in the BEC syllabus; to be replaced.
    topics: [],
    prompt: 'Which is the largest ocean on Earth?',
    options: ['Atlantic', 'Indian', 'Arctic', 'Pacific'],
    answerIndex: 3,
    explanation:
        'The Pacific Ocean is the largest and deepest ocean. It covers '
        'about a third of Earth\'s surface.',
    tip:
        'Rank lists (largest oceans, longest rivers) are popular. Learn the '
        'top three of each.',
  ),
  Question(
    id: 'g2',
    subject: Subject.geography,
    topics: ['0584/1/1.2'],
    prompt:
        'Which line of latitude divides Earth into the Northern and '
        'Southern Hemispheres?',
    options: ['Prime Meridian', 'Equator', 'Tropic of Cancer', 'Arctic Circle'],
    answerIndex: 1,
    explanation:
        'The Equator (0° latitude) splits north from south. The Prime '
        'Meridian (0° longitude) splits east from west.',
    tip:
        'Latitude lines run flat like the rungs of a ladder ("lat is flat"); '
        'longitude lines run long, from pole to pole.',
  ),
  Question(
    id: 'g3',
    subject: Subject.geography,
    // Not in the BEC syllabus; to be replaced.
    topics: [],
    prompt: 'What is the longest river in Africa?',
    options: ['Congo', 'Niger', 'Nile', 'Zambezi'],
    answerIndex: 2,
    explanation:
        'The Nile, at roughly 6,650 km, is Africa\'s longest river. It '
        'flows north into the Mediterranean Sea.',
    tip:
        'Link facts together: the Nile flows north through Egypt to the '
        'Mediterranean. One linked story is easier to recall than three facts.',
  ),
  Question(
    id: 'g4',
    subject: Subject.geography,
    // Not in the BEC syllabus; to be replaced.
    topics: [],
    prompt: 'How many continents are there (by the most common convention)?',
    options: ['5', '6', '7', '8'],
    answerIndex: 2,
    explanation:
        'The common model has seven: Africa, Antarctica, Asia, '
        'Australia/Oceania, Europe, North America and South America.',
    tip:
        'When a question says "by convention", answer with the standard model '
        'taught in your syllabus.',
  ),
  Question(
    id: 'g5',
    subject: Subject.geography,
    topics: ['0584/2/2.1'],
    prompt: 'What type of rock forms from cooled magma or lava?',
    options: ['Sedimentary', 'Metamorphic', 'Igneous', 'Limestone'],
    answerIndex: 2,
    explanation:
        'Igneous rock forms when molten rock cools and hardens. '
        'Sedimentary rock forms from layers of sediment; metamorphic rock is '
        'changed by heat and pressure.',
    tip:
        '"Ignis" is Latin for fire. Word roots can unlock many science and '
        'geography terms.',
  ),
  Question(
    id: 'g6',
    subject: Subject.geography,
    topics: ['0584/1/1.2'],
    prompt: 'What does a map\'s scale tell you?',
    options: [
      'The direction of north',
      'The height of the land',
      'The ratio between map distance and real distance',
      'The age of the map',
    ],
    answerIndex: 2,
    explanation:
        'A scale such as 1:50,000 means 1 cm on the map is 50,000 cm '
        '(0.5 km) on the ground.',
    tip:
        'Practise converting scales into km. It comes up in map-work '
        'questions every year.',
  ),

  // ---------------- Social Studies (Subject.history) ----------------
  Question(
    id: 'h1',
    subject: Subject.history,
    topics: ['0585/3/3.3'],
    prompt: 'In a democracy, who holds ultimate political power?',
    options: [
      'The military',
      'The citizens',
      'A single ruler',
      'Religious '
          'leaders',
    ],
    answerIndex: 1,
    explanation:
        '"Democracy" comes from the Greek "demos" (people) and '
        '"kratos" (power or rule): power rests with the citizens.',
    tip:
        'Use word origins to work out unfamiliar terms (autocracy, '
        'theocracy, monarchy).',
  ),
  Question(
    id: 'h2',
    subject: Subject.history,
    topics: ['0585/4/4.4', '0583/7/7.1/united-nations-organisation'],
    prompt:
        'Which organisation was founded in 1945 to promote international '
        'peace and cooperation?',
    options: [
      'League of Nations',
      'United Nations',
      'European Union',
      'African Union',
    ],
    answerIndex: 1,
    explanation:
        'The United Nations was founded in 1945 after World War II. '
        'The League of Nations, founded in 1920, came before it.',
    tip:
        'Put events on a timeline. Knowing what came before and after removes '
        'wrong options quickly.',
  ),
  Question(
    id: 'h3',
    subject: Subject.history,
    topics: ['0585/3/3.3'],
    prompt: 'What is a constitution?',
    options: [
      'A list of national holidays',
      'The supreme law setting out how a country is governed',
      'A record of election results',
      'A trade agreement',
    ],
    answerIndex: 1,
    explanation:
        'A constitution is a country\'s highest law. It defines the '
        'structure of government and the rights of citizens.',
    tip:
        'For definition questions, find the option that would still be true '
        'for every country. That is usually the general definition.',
  ),
  Question(
    id: 'h4',
    subject: Subject.history,
    topics: ['0585/3/3.3'],
    prompt:
        'The three arms of government are usually the executive, the '
        'legislature and…',
    options: ['The police', 'The judiciary', 'The media', 'The civil service'],
    answerIndex: 1,
    explanation:
        'The judiciary (the courts) interprets the law. The '
        'legislature makes laws and the executive carries them out. This is the '
        'separation of powers.',
    tip:
        'Make each word a job: legislature = make laws, executive = carry '
        'them out, judiciary = judge.',
  ),
  Question(
    id: 'h5',
    subject: Subject.history,
    // Not in the BEC syllabus; to be replaced.
    topics: [],
    prompt: 'The Industrial Revolution began in which country?',
    options: ['France', 'United States', 'Great Britain', 'Germany'],
    answerIndex: 2,
    explanation:
        'It began in Great Britain in the late 18th century, driven by '
        'coal, iron and steam-powered machinery.',
    tip:
        'When studying a big event, note the 3 Ws: where, when and why. '
        'Examiners ask about all three.',
  ),
  Question(
    id: 'h6',
    subject: Subject.history,
    topics: ['0585/1/1.2', '0583/1/1.1/sources-of-history'],
    prompt: 'What is a primary source in history?',
    options: [
      'A textbook written today',
      'Evidence created at the time being studied',
      'A summary in an encyclopedia',
      'A documentary film made last year',
    ],
    answerIndex: 1,
    explanation:
        'Primary sources come from the period itself, such as letters, '
        'photographs and official records. Textbooks are secondary sources.',
    tip:
        'Ask "was the author there at the time?" Yes means primary; no means '
        'secondary.',
  ),
];

List<Question> questionsFor(Subject s) =>
    questionBank.where((q) => q.subject == s).toList();

/// Picks [count] questions deterministically for [seed] so every player gets
/// the same daily set. Without a [subject], picks from [Subject.general].
/// [multipleChoiceOnly] leaves out typed questions, for timed shared games.
/// The pool is sorted by id first, so the pick doesn't depend on the order
/// questions arrived in.
List<Question> pickQuestions(
  int seed,
  int count, {
  Subject? subject,
  bool multipleChoiceOnly = false,
}) {
  final pool =
      (subject == null
              ? questionBank
                    .where((q) => Subject.general.contains(q.subject))
                    .toList()
              : questionsFor(subject))
          .where((q) => !multipleChoiceOnly || q.isMultipleChoice)
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));
  pool.shuffle(Random(seed));
  return pool.take(count).toList();
}
