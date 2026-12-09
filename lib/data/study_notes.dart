import '../core/models.dart';

const List<StudyNote> studyNotes = [
  StudyNote(
    id: 'active-recall',
    title: 'Active Recall: Test Yourself',
    summary:
        'Re-reading feels productive, but pulling answers out of memory '
        'builds far stronger learning.',
    minutes: 3,
    sections: [
      (
        'What it is',
        'Active recall means closing the book and trying to remember the '
            'material yourself. Each time you retrieve something, you '
            'strengthen the memory of it.',
      ),
      (
        'How to do it',
        '• After reading a page, cover it and write down everything you '
            'remember.\n'
            '• Turn headings into questions ("What causes erosion?") and '
            'answer them out loud.\n'
            '• Use flashcards: question on the front, answer on the back.\n'
            '• Do Mind Arena practice quizzes before you feel "ready". '
            'Mistakes now save marks later.',
      ),
      (
        'Why wrong answers help',
        'Getting something wrong and then seeing the explanation makes the '
            'correct answer stick better than if you had never been tested. '
            'Treat every wrong answer as a free lesson.',
      ),
    ],
  ),
  StudyNote(
    id: 'spaced-repetition',
    title: 'Spaced Repetition: Beat Forgetting',
    summary:
        'Review just before you forget. Short, spaced sessions beat one '
        'long cram.',
    minutes: 3,
    sections: [
      (
        'The forgetting curve',
        'Without review, most new information fades within days. Every '
            'well-timed review flattens the curve, so the memory lasts '
            'longer.',
      ),
      (
        'A simple schedule',
        'Review new material after 1 day, then 3 days, then 1 week, then 2 '
            'weeks. If you forget something, start its schedule again.',
      ),
      (
        'Make it a habit',
        'Daily Challenges are built for this. Ten focused minutes every day '
            'does more than three hours the night before an exam. Protect your '
            'streak!',
      ),
    ],
  ),
  StudyNote(
    id: 'mcq-strategy',
    title: 'Tackling Multiple-Choice Questions',
    summary:
        'A step-by-step method for MCQs, even when you are not sure of '
        'the answer.',
    minutes: 4,
    sections: [
      (
        '1. Answer before you look',
        'Read the question and predict the answer before reading the options. '
            'If your prediction is listed, it is probably right.',
      ),
      (
        '2. Eliminate',
        'Cross out options you know are wrong. Going from 4 options to 2 '
            'doubles your chance of guessing correctly.',
      ),
      (
        '3. Watch the keywords',
        'Words such as NOT, EXCEPT, ALWAYS, NEVER and "most likely" change '
            'the question completely. Underline them.',
      ),
      (
        '4. Beware of traps',
        'Distractors are designed around common mistakes: the antonym, the '
            'area instead of the perimeter, the reversed inputs and outputs. '
            'If an answer looks too easy, double-check it.',
      ),
      (
        '5. Don\'t get stuck',
        'Mark hard questions, move on and come back. A fresh look often '
            'helps, and you will not lose time you need for easy marks.',
      ),
    ],
  ),
  StudyNote(
    id: 'exam-time',
    title: 'Managing Time in Exams',
    summary:
        'Split your time by marks, bank the easy points and leave time to '
        'check.',
    minutes: 3,
    sections: [
      (
        'Minutes per mark',
        'Divide the exam time by the total marks. For a 90-minute paper worth '
            '100 marks, that is about 0.9 minutes per mark, so a 10-mark '
            'question gets about 9 minutes.',
      ),
      (
        'Easy marks first',
        'Skim the paper and answer the questions you are confident about '
            'first. This builds momentum and secures your marks.',
      ),
      (
        'Save 10 minutes',
        'Leave time at the end to check units, signs and unanswered '
            'questions. Never leave a multiple-choice question blank.',
      ),
    ],
  ),
  StudyNote(
    id: 'read-the-question',
    title: 'Read the Question Twice',
    summary:
        'Many lost marks come from misreading, not from not knowing the '
        'answer.',
    minutes: 2,
    sections: [
      (
        'Command words',
        '"State" means a short fact. "Describe" means say what happens. '
            '"Explain" means say why it happens. "Compare" means give '
            'similarities AND differences. Match your answer to the command '
            'word.',
      ),
      (
        'Highlight the details',
        'Circle numbers, units and conditions ("at sea level", "in cm²"). '
            'Examiners include them deliberately.',
      ),
      (
        'Re-read before answering',
        'After you have an answer, read the question once more and ask: '
            '"Did I answer what was actually asked?"',
      ),
    ],
  ),
  StudyNote(
    id: 'exam-nerves',
    title: 'Staying Calm Under Pressure',
    summary:
        'Simple techniques to keep a clear head in timed challenges and '
        'exams.',
    minutes: 2,
    sections: [
      (
        'Box breathing',
        'Breathe in for 4 seconds, hold for 4, breathe out for 4 and hold for '
            '4. Repeat three times. It slows your heart rate and helps you '
            'focus.',
      ),
      (
        'Practise under pressure',
        'Timed Mind Arena challenges and duels let you practise performing '
            'under pressure, so the real exam feels familiar.',
      ),
      (
        'One question at a time',
        'If you blank on a question, move on. Panic spreads, but so does '
            'confidence. Win the next question.',
      ),
    ],
  ),
];
