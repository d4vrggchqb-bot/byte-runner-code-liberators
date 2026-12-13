extends RefCounted
class_name QuizQuestionBank

const QUESTION_PATH := "res://Data/Quiz/questions.json"
const CATEGORIES := [
	"Programming fundamentals",
	"Variables and data types",
	"Operators and arithmetic",
	"Conditional statements",
	"Loops and control structures",
	"Arrays and data structures",
	"Basic computer concepts"
]


static func load_questions() -> Array[Dictionary]:
	var file := FileAccess.open(QUESTION_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open quiz data: " + QUESTION_PATH)
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("questions") or not parsed["questions"] is Array:
		push_error("Quiz question data has an invalid root structure")
		return []
	var questions: Array[Dictionary] = []
	for entry in parsed["questions"]:
		if not _is_valid_question(entry):
			push_error("Skipping invalid quiz question entry")
			continue
		questions.append(entry)
	return questions


static func _is_valid_question(entry: Variant) -> bool:
	if not entry is Dictionary:
		return false
	for key in ["id", "topic", "difficulty", "question", "options", "correct_index", "explanation", "reward"]:
		if not entry.has(key):
			return false
	if not CATEGORIES.has(String(entry["topic"])):
		return false
	if not entry["options"] is Array or entry["options"].size() != 4:
		return false
	if int(entry["correct_index"]) < 0 or int(entry["correct_index"]) > 3:
		return false
	if int(entry["difficulty"]) < 0 or int(entry["difficulty"]) > 2:
		return false
	return true
