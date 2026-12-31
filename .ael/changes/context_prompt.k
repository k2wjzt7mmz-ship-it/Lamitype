import ael.change
import ael.ref

change.Change("context_prompt_file") {
    title = "Context prompt file"
    statement = "Add a user-editable ASR context prompt file that reaches every dictation and caption transcription path."
    description = "Planned in four parts: an AsrContext reader with mtime hot reload and a 500-character cap at AppSupportPaths.asrContextFileURL, context forwarding on the batch dictation engine, live dictation recognizer, and live caption worker paths, a DictationPane file row beside the custom dictionary row, and context prompt tests with decoder parity coverage."
    rationale = "User vocabulary and domain names should reach Qwen3-ASR through its system prompt without retraining or dictionary-only post-processing."
    base = "echodraft-trial"
    motivated_by = [ref.requirement("asr_context_prompt"), ref.requirement("dictation_to_cursor"), ref.requirement("live_captioning"), ref.assumption("user_edits_support_files_externally")]
}
