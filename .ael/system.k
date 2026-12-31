import ael
import ael.impl
import ael.ref

# Lamitype is a macOS menu bar app for dictation, live captions, text polish,
# and text translation. Swift sources are outside AEL's Tree-sitter languages,
# so claims bind to whole files and test files rather than AST symbols.

ael.Requirement("dictation_to_cursor") {
    title = "Dictation to cursor"
    statement = "A held dictation hotkey captures speech, transcribes it, post-processes it, and inserts text at the cursor."
    description = "The default local path runs Qwen3-ASR on device through MLX. OpenAI and Gemini engines are opt-in cloud alternatives. TapArbiter decides whether a press is dictation, translation, polish, or a chord."
}

ael.Requirement("asr_context_prompt") {
    title = "ASR context prompt file"
    statement = "A user-editable context prompt file feeds every local Qwen3-ASR dictation and caption transcription path."
    description = "asr_context.txt lines are trimmed, # comments and blank lines ignored, joined with newlines, hot-reloaded by mtime, and capped at 500 characters. Missing, blank, or comment-only files return nil without creating the file. Cloud engines do not accept a context."
}

ael.Requirement("live_captioning") {
    title = "Live captioning"
    statement = "Lamitype captions microphone or single-app system audio as VAD-delimited segments in a floating panel."
    description = "Local captions run Qwen3-ASR with Silero VAD. Cloud-translated captions use OpenAI and are session-only, never persisted or started silently at launch."
}

ael.Requirement("text_polish") {
    title = "Selection text polish"
    statement = "A double tap of the dictation key polishes the current selection in place using on-device Foundation Models."
    description = "Availability requires macOS 26 and Apple Intelligence. Polish results pass the prompt-rule validator before insertion; users can opt into auto-polishing dictation output."
}

ael.Requirement("text_translation") {
    title = "Selection translation"
    statement = "A quick tap with selected text translates that selection into the configured target language."
    description = "Translation uses the configured cloud provider key and shows the result in a floating card before insertion."
}

ael.Requirement("custom_dictionary") {
    title = "Custom dictionary"
    statement = "A user-editable text dictionary replaces recognized phrases after deterministic post-processing without code changes."
    description = "Rules live in dictionary.txt, one source -> target rule per line, with # comments and longest-match, single-pass, case-insensitive source matching."
}

ael.Requirement("eval_mode_review") {
    title = "Eval mode review"
    statement = "Lamitype captures dictation samples and raw model output for review and export in an in-app evaluation window."
    description = "Eval sessions isolate data under eval.noindex and clear orphaned sessions at launch."
}

ael.Requirement("ios_server_proxy") {
    title = "iOS companion server"
    statement = "A Python HTTP server proxies iOS keyboard audio to mlx-audio and converts results to Traditional Chinese."
    description = "scripts/ios_server.py accepts HTTP POST audio, calls the local mlx-audio backend, and applies OpenCC s2twp before returning JSON text."
}

ael.Requirement("app_support_continuity") {
    title = "App support continuity"
    statement = "Upgrades from HushType keep user files under the Lamitype application support root without data loss."
    description = "AppSupportMigrator moves, merges, or links legacy HushType storage into Lamitype and leaves a legacy symlink for older tools."
}

ael.Constraint("macos_app_platform") {
    title = "macOS app platform"
    statement = "Lamitype runs as an AppKit menu bar app on macOS 15 or newer with Swift 5 language mode."
    category = "platform"
    scope = [ref.component("app_shell"), ref.component("settings_ui"), ref.component("text_insertion")]
}

ael.Constraint("single_support_root") {
    title = "Single support root"
    statement = "Every user-editable Lamitype file resolves under one launch-frozen application support root."
    description = "AppSupportPaths.rootURL is configured once during launch preflight after migration and cannot be reconfigured later."
    category = "policy"
    scope = [ref.component("app_support"), ref.component("app_config"), ref.component("post_processing")]
}

ael.Constraint("cloud_opt_in") {
    title = "Cloud provider opt-in"
    statement = "Cloud transcription and translation run only after the user selects the provider and supplies its key."
    description = "Keys live in openai.json or gemini.json under the support root. Cloud Live Caption is session-only and never starts at launch."
    category = "policy"
    scope = [ref.component("dictation_engines"), ref.component("polish_translation"), ref.component("live_captions")]
}

ael.Constraint("local_on_device_inference") {
    title = "On-device local inference"
    statement = "Local transcription runs on device through MLX without sending audio to any server."
    description = "Model weights may be downloaded from Hugging Face on first use or when the cache is incomplete; inference itself stays local."
    category = "platform"
    scope = [ref.component("dictation_engines"), ref.component("live_captions"), ref.component("speech_swift_engine")]
}

ael.Invariant("postprocess_order") {
    title = "Deterministic post-processing order"
    statement = "Dictation post-processing runs OpenCC conversion, ITN, dictionary replacement, then Chinese punctuation cleanup in that order."
    description = "Each stage is deterministic and runs on the previous stage's text. Script classification is taken once from raw ASR output. Missing opencc or a malformed dictionary line degrades that stage without failing dictation."
    category = "consistency"
    scope = [ref.component("post_processing"), ref.component("post_processing").operation("apply_dictation_postprocessing")]
    assumes = [ref.assumption("opencc_binary_available")]
}

ael.Invariant("custom_dictionary_hot_reload") {
    title = "Dictionary reloads on change"
    statement = "Dictionary entries reload before each transcription only when the file modification time changed."
    description = "The cache is cleared when the file disappears. A single stat call is cheap enough to run before every transcription."
    category = "consistency"
    scope = [ref.component("post_processing"), ref.component("post_processing").state("dictionary_cache")]
    assumes = [ref.assumption("user_edits_support_files_externally")]
}

ael.Invariant("asr_context_file_contract") {
    title = "Context prompt file contract"
    statement = "The ASR context prompt contains trimmed non-comment lines, returns nil when missing or empty, and is capped at 500 characters."
    description = "Reading stats the file and reloads only when mtime changes; it never creates the file. Longer prompt text is truncated with a warning. Local batch dictation, live dictation, and live caption paths pass the result as context."
    category = "consistency"
    scope = [ref.component("asr_context"), ref.component("asr_context").operation("current_prompt"), ref.component("dictation_engines").operation("transcribe_dictation"), ref.component("live_captions").operation("recognize_utterance")]
    assumes = [ref.assumption("user_edits_support_files_externally")]
}

ael.Invariant("atomic_local_model_switch") {
    title = "Atomic local model switch"
    statement = "Switching the local model swaps the new model in only after its load succeeds, and failures keep the old model."
    description = "A generation counter fences stale load completions and cancels pending switches. Unloading cancels any in-flight switch."
    category = "safety"
    scope = [ref.component("dictation_engines"), ref.component("dictation_engines").state("loaded_local_model"), ref.component("dictation_engines").operation("switch_local_model")]
}

ael.Invariant("support_root_frozen") {
    title = "Support root frozen at launch"
    statement = "The application support root is chosen once at launch and every consumer reads that same frozen root."
    description = "Reconfiguring the root to a different URL trips a precondition failure. Migration runs before any setting or support file write."
    category = "safety"
    scope = [ref.component("app_support"), ref.component("app_support").state("support_root")]
}

ael.Invariant("live_recognition_complete_only") {
    title = "Live recognition completes only at EOS"
    statement = "A live recognition result counts as complete only when decoding ends at EOS rather than hitting the token cap."
    description = "Incomplete live results keep the recording for recovery instead of inserting truncated text."
    category = "safety"
    scope = [ref.component("live_captions"), ref.component("live_captions").operation("recognize_utterance")]
}

ael.Component("asr_context") {
    title = "ASR context prompt"
    statement = "Reads the user-editable context prompt file and caches its mtime-derived text for transcription."
    description = "AsrContext mirrors the dictionary file reader pattern: one lock, mtime hot reload, deletion clearing, a test seam URL override, and a 500-character cap. Reading never creates the file."
    uses = [ref.component("app_support")]
    satisfies = [ref.requirement("asr_context_prompt")]
    preserves = [ref.invariant("asr_context_file_contract")]
}

ael.Component("app_shell") {
    title = "App shell"
    statement = "Owns the menu bar lifecycle, hotkey arbitration, and dictation press admission."
    description = "AppDelegate wires capture, engines, live captions, settings, and insertion. TapArbiter decides single tap, chord, and hold gestures. StatusBarController exposes menu state."
    uses = [ref.component("audio_capture"), ref.component("dictation_engines"), ref.component("asr_context"), ref.component("text_insertion"), ref.component("live_captions"), ref.component("polish_translation"), ref.component("settings_ui"), ref.component("app_support"), ref.component("app_config"), ref.component("eval_mode")]
    satisfies = [ref.requirement("dictation_to_cursor")]
}

ael.Component("audio_capture") {
    title = "Audio capture"
    statement = "Captures microphone and system audio samples for dictation and live captions."
    description = "AudioCaptureService enforces the dictation duration cap and surfaces capture errors. SystemAudioSource captures one running app through ScreenCaptureKit; MicAudioSource feeds the microphone."
    satisfies = [ref.requirement("dictation_to_cursor"), ref.requirement("live_captioning")]
}

ael.Component("dictation_engines") {
    title = "Dictation engines"
    statement = "Runs local Qwen3-ASR or cloud ASR engines and returns post-processed dictation text."
    description = "Qwen3TranscriptionEngine owns local model load, swap, unload, and progress replay. OpenAITranscribeEngine and GeminiTranscribeEngine cover cloud dictation. LiveQwenRecognizer adapts the same model to live dictation metadata."
    uses = [ref.component("speech_swift_engine"), ref.component("post_processing"), ref.component("asr_context"), ref.component("app_support")]
    satisfies = [ref.requirement("dictation_to_cursor")]
    preserves = [ref.invariant("atomic_local_model_switch")]
}

ael.Component("post_processing") {
    title = "Post-processing"
    statement = "Transforms raw ASR text through deterministic language, number, dictionary, and punctuation stages."
    description = "DictationPostProcessor orders OpenCC s2twp, ITN, DictionaryReplacer, and PunctuationNormalizer. Live captions use a separate ordered queue from OpenCC through FillerFilter and DictionaryReplacer."
    uses = [ref.component("app_config"), ref.component("app_support")]
    satisfies = [ref.requirement("custom_dictionary"), ref.requirement("dictation_to_cursor")]
    preserves = [ref.invariant("postprocess_order"), ref.invariant("custom_dictionary_hot_reload")]
}

ael.Component("text_insertion") {
    title = "Text insertion"
    statement = "Inserts recognized or polished text at the captured cursor target after restoring focus."
    description = "TextInserter inserts by pasteboard with cursor focus restoration and keeps live paste gates from injecting into denied targets."
    satisfies = [ref.requirement("dictation_to_cursor"), ref.requirement("text_polish"), ref.requirement("text_translation")]
}

ael.Component("live_captions") {
    title = "Live captions"
    statement = "Coordinates caption audio sources, VAD-guided transcription workers, segment buffering, and the floating caption panel."
    description = "LiveCaptionManager owns start, stop, source switching, force-split timing, and cloud watchdog state. LiveCaptionWorker confines VAD and ASR state to one actor. LocalQwen3Backend adapts worker segments to backend events."
    uses = [ref.component("speech_swift_engine"), ref.component("audio_capture"), ref.component("dictation_engines"), ref.component("post_processing"), ref.component("asr_context"), ref.component("polish_translation"), ref.component("app_config"), ref.component("app_support")]
    satisfies = [ref.requirement("live_captioning")]
    preserves = [ref.invariant("live_recognition_complete_only")]
}

ael.Component("polish_translation") {
    title = "Polish and translation"
    statement = "Polishes or translates the current text selection and validates results before insertion."
    description = "TextPolisher gates on macOS 26 Foundation Models availability, reruns failed validation within a budget, and exposes a prompt override. OpenAITranslateBackend serves selection translation and cloud caption translation."
    uses = [ref.component("app_support"), ref.component("app_config")]
    satisfies = [ref.requirement("text_polish"), ref.requirement("text_translation")]
}

ael.Component("settings_ui") {
    title = "Settings UI"
    statement = "Presents settings panes, file rows, status labels, and model and shortcut controls."
    description = "The Settings package builds panes for dictation, captions, general behavior, shortcuts, cloud, models, text, and about. DictationPane shows the dictionary file row and opens user files."
    uses = [ref.component("app_config"), ref.component("app_support"), ref.component("live_captions"), ref.component("polish_translation")]
}

ael.Component("app_support") {
    title = "Application support storage"
    statement = "Resolves the single application support root and migrates legacy HushType storage into Lamitype."
    description = "AppSupportPaths fixes the root URL and derives file URLs for dictionary, prompt overrides, API keys, live caption tuning, and eval data. AppSupportMigrator handles move, reconcile, symlink, and failure categories."
    satisfies = [ref.requirement("app_support_continuity")]
    preserves = [ref.invariant("support_root_frozen")]
}

ael.Component("app_config") {
    title = "App configuration"
    statement = "Stores user preferences and derives the file URLs that depend on the support root."
    description = "AppConfig wraps UserDefaults keys with hushtype.* names and stamps a fresh-install defaults profile before any launch write. Reading defaults never writes an upgrade preference."
    uses = [ref.component("app_support")]
}

ael.Component("eval_mode") {
    title = "Eval mode"
    statement = "Collects dictation samples, exports evaluation data, and renders the evaluation window and prompt rules."
    description = "EvalStore isolates sessions under eval.noindex and removes orphaned sessions. EvalWindow presents prompt editing, reruns, and export."
    uses = [ref.component("app_support"), ref.component("app_config")]
    satisfies = [ref.requirement("eval_mode_review")]
}

ael.Component("ios_server_scripts") {
    title = "iOS server scripts"
    statement = "Provides the Python iOS transcription proxy and the rename-closure audit script."
    description = "ios_server.py fronts mlx-audio with OpenCC conversion. check_rename_closure.py fails on unapproved HushType residue. These scripts run outside the Swift app."
    satisfies = [ref.requirement("ios_server_proxy")]
}

ael.Component("speech_swift_engine") {
    title = "speech-swift engine"
    statement = "Supplies Qwen3-ASR, speech VAD, and audio utilities as a sibling Swift package."
    external = True
    description = "Lamitype links the local speech-swift package through SwiftPM. The package owns model loading, decoding, VAD, and audio helpers; Lamitype owns app orchestration and post-processing."
}

ael.Interface("dictionary_file_format") {
    title = "Dictionary file format"
    statement = "A plain text dictionary file holds one source to target rule per line with # comments."
    mechanism = "format"
    compatibility = "Lines separating source and target with -> or Unicode arrow; source matches case-insensitively, target is literal."
    preserves = [ref.invariant("custom_dictionary_hot_reload")]
}

ael.Interface("support_directory_layout") {
    title = "Support directory layout"
    statement = "The Lamitype application support directory holds dictionary, prompt overrides, API keys, tuning, and eval files."
    mechanism = "format"
    compatibility = "Legacy HushType directory becomes a symlink to the Lamitype root after migration."
    preserves = [ref.invariant("support_root_frozen")]
}

ael.Interface("ios_server_http") {
    title = "iOS server HTTP API"
    statement = "The iOS server accepts audio over HTTP POST and returns JSON transcription text."
    mechanism = "wire"
    compatibility = "Local HTTP API used by the iOS keyboard; the Python server proxies mlx-audio and applies OpenCC."
}

ael.State(ref.component("app_support"), "support_root") {
    title = "Frozen support root"
    statement = "The application support root URL is chosen once and shared by every consumer."
    form = "store"
    persistence = "disk"
    access = "shared_read"
    concurrency = "mutex"
    consistency = "frozen after launch preflight"
    preserves = [ref.invariant("support_root_frozen")]
}

ael.State(ref.component("app_support"), "dictionary_file") {
    title = "Dictionary file"
    statement = "A user-editable text file stores custom replacement rules on disk."
    description = "Users edit the file in external editors. Missing or empty files behave as no entries."
    form = "store"
    persistence = "disk"
    access = "shared_write"
}

ael.State(ref.component("app_config"), "user_defaults") {
    title = "User defaults"
    statement = "UserDefaults stores preferences and shortcut bindings for the application."
    description = "Reading defaults never writes an unset preference; first launch stamps a defaults profile before other writes."
    form = "store"
    persistence = "disk"
    access = "owner_only"
}

ael.State(ref.component("dictation_engines"), "loaded_local_model") {
    title = "Loaded local model"
    statement = "One Qwen3-ASR model instance and its generation counter are held under a load lock."
    description = "The lock guards model pointer, generation, in-flight load task, and progress replay state. The model is swapped only after a successful load."
    form = "model"
    persistence = "memory"
    access = "owner_only"
    concurrency = "mutex"
    preserves = [ref.invariant("atomic_local_model_switch")]
}

ael.State(ref.component("post_processing"), "dictionary_cache") {
    title = "Dictionary cache"
    statement = "Parsed dictionary entries and the last modification date are cached in memory."
    description = "Entries are sorted by source length descending for longest-match replacement. The cache reloads only when stat reports a different mtime."
    form = "cache"
    persistence = "memory"
    access = "owner_only"
    concurrency = "mutex"
    derived_from = ref.component("app_support").state("dictionary_file")
    invalidation = "Reload when the dictionary file mtime changes or the file disappears; clear on deletion."
}

ael.State(ref.component("asr_context"), "prompt_file") {
    title = "Context prompt file"
    statement = "A user-editable text file stores optional hotword and context prompt lines on disk."
    description = "Users edit asr_context.txt outside the app. Missing or comment-only files behave as no prompt."
    form = "store"
    persistence = "disk"
    access = "shared_write"
}

ael.State(ref.component("asr_context"), "cached_prompt") {
    title = "Cached context prompt"
    statement = "The parsed prompt text and last modification date are cached in memory."
    form = "cache"
    persistence = "memory"
    access = "owner_only"
    concurrency = "mutex"
    derived_from = ref.component("asr_context").state("prompt_file")
    invalidation = "Reload when the file modification time changes or the file disappears; clear on deletion."
    preserves = [ref.invariant("asr_context_file_contract")]
}

ael.Operation(ref.component("asr_context"), "current_prompt") {
    title = "Read current context prompt"
    statement = "Returns trimmed non-comment lines joined by newlines, reloading only when the file modification time changed."
    description = "Missing, blank, or comment-only files return nil and never create the file. Text over 500 characters is truncated with a warning log. A single stat call runs before each transcription."
    pre = ["The application support root is configured."]
    post = ["Returned prompt is at most 500 characters and matches the latest file contents on an mtime change."]
    reads = [ref.component("asr_context").state("prompt_file"), ref.component("asr_context").state("cached_prompt")]
    writes = [ref.component("asr_context").state("cached_prompt")]
    errors = {read_failed = "Unreadable files return nil and clear cached state with a warning."}
    satisfies = [ref.requirement("asr_context_prompt")]
    preserves = [ref.invariant("asr_context_file_contract")]
}

ael.Operation(ref.component("app_shell"), "accept_dictation_gesture") {
    title = "Accept dictation gesture"
    statement = "TapArbiter classifies a hotkey press or release as dictation, chord, translation, polish, or rejection."
    description = "A release after the hold threshold starts dictation; a short tap starts translation or polish depending on selection and bindings."
    pre = ["The physical hotkey is configured and enabled.", "No conflicting capture or caption session is active."]
    post = ["Exactly one action is selected for the press."]
    errors = {blocked = "Another session or secure input blocks the gesture and shows a notice."}
}

ael.Operation(ref.component("audio_capture"), "capture_dictation") {
    title = "Capture dictation audio"
    statement = "Records microphone samples from the press until release or the duration cap and returns 16 kHz mono samples."
    description = "Capture failures surface permission, device, and interruption errors. Excessive duration stops at the cap and shows a notice."
    pre = ["Microphone permission is granted.", "No other capture owns the input device."]
    post = ["Returned audio is 16 kHz mono Float32 samples of the physical hold."]
    errors = {permission_denied = "No audio is returned; the app shows a permission notice.", device_lost = "The active recording is cancelled and no transcript is inserted.", duration_cap = "Recording stops at the cap and proceeds with captured audio."}
    satisfies = [ref.requirement("dictation_to_cursor")]
}

ael.Operation(ref.component("audio_capture"), "capture_system_audio") {
    title = "Capture system audio"
    statement = "Streams one running app's audio through ScreenCaptureKit for live captions."
    pre = ["The user selected the source app and granted screen and audio capture permission."]
    post = ["The caption backend receives audio chunks until the source stops."]
    errors = {denied = "Caption start stops and the manager reports the capture error.", source_exited = "The caption session stops when the app terminates."}
    satisfies = [ref.requirement("live_captioning")]
}

ael.Operation(ref.component("dictation_engines"), "load_local_model") {
    title = "Load local model"
    statement = "Loads the configured local Qwen3-ASR weights and publishes progress to registered handlers."
    post = ["On success the model is installed with an incremented generation.", "On failure the previous model stays installed."]
    errors = {not_found = "The model cannot be resolved and the load fails.", cancelled = "The pending load is discarded without replacing the current model."}
    satisfies = [ref.requirement("dictation_to_cursor")]
    preserves = [ref.invariant("atomic_local_model_switch")]
}

ael.Operation(ref.component("dictation_engines"), "switch_local_model") {
    title = "Switch local model"
    statement = "Loads a new local model beside the current one and swaps it in only after the new load succeeds."
    description = "Progress handlers replay the latest progress state for late subscribers. Unloading during the switch cancels the switch."
    pre = ["A local engine exists and no conflicting model operation is busy."]
    post = ["The new model serves subsequent transcriptions or the old model remains installed."]
    errors = {not_loaded = "No model is currently installed.", busy = "Another switch or load is already in flight.", cancelled = "The pending load is abandoned and the old model stays installed."}
    preserves = [ref.invariant("atomic_local_model_switch")]
    satisfies = [ref.requirement("dictation_to_cursor")]
}

ael.Operation(ref.component("dictation_engines"), "unload_local_model") {
    title = "Unload local model"
    statement = "Clears the loaded model, cancels any in-flight load, and advances the load generation."
    post = ["No model is installed and pending loads cannot commit."]
}

ael.Operation(ref.component("dictation_engines"), "transcribe_dictation") {
    title = "Transcribe dictation"
    statement = "Sends captured audio to the selected engine and returns final post-processed text."
    description = "The local engine passes the current ASR context prompt and requires a loaded model. Cloud engines ignore context and map authentication, rate limit, timeout, payload, and malformed response failures to TranscriptionError."
    pre = ["Audio samples are non-empty and the selected engine is ready."]
    post = ["Returned text passed deterministic post-processing."]
    calls = [ref.component("post_processing").operation("apply_dictation_postprocessing"), ref.component("asr_context").operation("current_prompt")]
    errors = {model_not_loaded = "Returns an empty string without recognition.", empty_audio = "Returns an empty string without recognition.", cloud_auth = "The caller reports the cloud failure and may offer local retry.", cloud_rate_limited = "The caller reports the cloud failure and may offer local retry."}
    satisfies = [ref.requirement("dictation_to_cursor")]
}

ael.Operation(ref.component("post_processing"), "apply_dictation_postprocessing") {
    title = "Apply dictation post-processing"
    statement = "Applies OpenCC, ITN, dictionary replacement, and Chinese punctuation cleanup in fixed order."
    description = "Script detection runs once on raw ASR output. Chinese-only stages skip non-Chinese scripts. OpenCC failure falls back to the input text."
    pre = ["Input is raw ASR text."]
    post = ["Output reflects every enabled stage applied in declared order."]
    calls = [ref.component("post_processing").operation("replace_dictionary")]
    errors = {opencc_unavailable = "Traditional conversion is skipped and later stages continue on the original text.", invalid_dictionary_line = "Malformed lines are skipped with a warning and valid rules still apply."}
    preserves = [ref.invariant("postprocess_order")]
    satisfies = [ref.requirement("custom_dictionary"), ref.requirement("dictation_to_cursor")]
}

ael.Operation(ref.component("post_processing"), "apply_live_postprocessing") {
    title = "Apply live post-processing"
    statement = "Processes committed caption segments in order through OpenCC, filler filtering, and dictionary replacement."
    description = "Local captions run all three stages; cloud translate captions run OpenCC only. Serialization on a dedicated queue keeps the cached dictionary safe."
    pre = ["A caption segment was emitted."]
    post = ["Rendered caption text reflects the enabled stages in order."]
    calls = [ref.component("post_processing").operation("replace_dictionary")]
    preserves = [ref.invariant("postprocess_order")]
    satisfies = [ref.requirement("live_captioning")]
}

ael.Operation(ref.component("post_processing"), "replace_dictionary") {
    title = "Replace dictionary terms"
    statement = "Reloads the dictionary if its mtime changed, then replaces longest matching sources in one non-cascading pass."
    description = "Matching ignores case on the source side and inserts the target verbatim. Overlapping occurrences are resolved longest-first. A missing file is a no-op."
    pre = ["Input text is ready for user rule replacement."]
    post = ["Output contains no cascading replacements from rules that only match later text."]
    errors = {missing_file = "Input is returned unchanged and cached entries are cleared.", empty_file = "Input is returned unchanged."}
    preserves = [ref.invariant("custom_dictionary_hot_reload")]
    satisfies = [ref.requirement("custom_dictionary")]
}

ael.Operation(ref.component("text_insertion"), "insert_text") {
    title = "Insert text at cursor"
    statement = "Restores the captured insertion target and inserts text at the cursor using the pasteboard."
    description = "Live paste denial rules prevent inserting into denied target processes. Restoring focus precedes paste; pasteboard items are preserved."
    pre = ["A target application was captured before dictation or polish."]
    post = ["Text appears at the target cursor or the insertion is refused with a notice."]
    errors = {target_unavailable = "Text is not injected; the caller reports the failure.", paste_denied = "The live paste gate refuses insertion into the target."}
    satisfies = [ref.requirement("dictation_to_cursor"), ref.requirement("text_polish"), ref.requirement("text_translation")]
}

ael.Operation(ref.component("live_captions"), "start_captioning") {
    title = "Start captioning"
    statement = "Creates the caption backend and audio source for the selected local or cloud capture mode."
    description = "Start flips the persisted caption state through the manager so the menu checkmark stays in sync. Local captions borrow the loaded local model and load it when needed."
    pre = ["No caption session is active or stopping.", "The selected audio source is available."]
    post = ["The caption panel is visible and audio flows to the backend."]
    errors = {already_active = "The request is ignored while a session is active.", model_unavailable = "Local caption start fails and reports the load error.", permission_denied = "Audio capture permission is missing and start stops."}
    satisfies = [ref.requirement("live_captioning")]
}

ael.Operation(ref.component("live_captions"), "stop_captioning") {
    title = "Stop captioning"
    statement = "Tears down the caption backend, audio source, timers, and panel while releasing resources."
    pre = ["A caption session may be active or stopping."]
    post = ["No caption audio or timer remains active and the menu state reports off."]
    satisfies = [ref.requirement("live_captioning")]
}

ael.Operation(ref.component("live_captions"), "recognize_utterance") {
    title = "Recognize live utterance"
    statement = "Transcribes a VAD-delimited audio span and completes caption output only when decoding reaches EOS."
    description = "LiveCaptionWorker slices samples from the rolling buffer for each speechEnded event. Force-split drains a long utterance without resetting VAD hysteresis. LiveQwenRecognizer reports generated tokens and EOS completion metadata."
    pre = ["Audio spans cover a non-empty speech segment at 16 kHz."]
    post = ["A complete segment is emitted or the recording is retained for recovery."]
    calls = [ref.component("asr_context").operation("current_prompt")]
    errors = {incomplete = "Ready-to-poll results are dropped and the recording is kept for recovery.", empty = "No speech is recognized for the segment.", unavailable = "The local model or tokenizer is unavailable."}
    preserves = [ref.invariant("live_recognition_complete_only")]
    satisfies = [ref.requirement("live_captioning")]
}

ael.Operation(ref.component("polish_translation"), "polish_selection") {
    title = "Polish selection"
    statement = "Rewrites the current text selection with on-device Foundation Models and validates the result."
    description = "Polish reruns within a bounded retry budget when validation fails. Availability is cached and refreshed on activation."
    pre = ["macOS 26 Foundation Models are available and the user enabled polish."]
    post = ["Validated polished text replaces the selection or the original stays unchanged."]
    errors = {unavailable = "Polish is offered as unavailable and does not run.", validation_failed = "The candidate is rejected and the original selection remains."}
    satisfies = [ref.requirement("text_polish")]
}

ael.Operation(ref.component("polish_translation"), "translate_selection") {
    title = "Translate selection"
    statement = "Translates the current selection into the configured target language through the selected cloud provider."
    pre = ["The provider key is configured and a selection is readable."]
    post = ["The translated text is shown in a card for insertion."]
    errors = {missing_key = "Translation shows a configuration error.", network = "Translation fails and reports the cloud error."}
    satisfies = [ref.requirement("text_translation")]
}

ael.Operation(ref.component("app_support"), "migrate_support_root") {
    title = "Migrate support root"
    statement = "Classifies legacy and current support directories and moves, merges, or links them into the Lamitype root."
    description = "The migrator distinguishes absent stores, real directories, symlinks, and foreign authority. A merge copies legacy data into the new root before removing the legacy store."
    pre = ["The application support parent directory is reachable."]
    post = ["Migration returns the selected root or a categorized failure stops launch before any write."]
    errors = {create_directory = "The new root cannot be created and launch aborts.", move = "Legacy data cannot be moved and launch aborts.", reconcile = "Merging legacy data fails and launch aborts.", divergent_roots = "The two directories cannot be reconciled safely and launch aborts."}
    satisfies = [ref.requirement("app_support_continuity")]
    preserves = [ref.invariant("support_root_frozen")]
}

ael.Operation(ref.component("app_config"), "stamp_fresh_install_defaults") {
    title = "Stamp fresh install defaults"
    statement = "Writes the current defaults profile only when no prior preferences or on-disk install exists."
    description = "Runs before any launch step writes a setting or support file so upgrades keep older defaults."
    pre = ["Launch preflight has inspected preferences and disk state."]
    post = ["Fresh installs carry the current profile and upgrades stay unstamped."]
}

ael.Operation(ref.component("settings_ui"), "open_user_file") {
    title = "Open user file"
    statement = "Opens a user-editable support file from its settings row and refreshes the row status."
    description = "DictationPane uses shared FileSettingRow rows to open the dictionary and context prompt files; the context row creates an empty file when missing before opening it."
    pre = ["The settings window is visible and the support root is configured."]
    post = ["The file opens in the default editor or the status note explains the failure."]
}

ael.Operation(ref.component("eval_mode"), "record_eval_sample") {
    title = "Record eval sample"
    statement = "Stores dictation audio, reference text, and model output for an isolated eval session."
    pre = ["Eval mode is enabled and the session store accepted a new session."]
    post = ["The sample is available for review and export."]
    satisfies = [ref.requirement("eval_mode_review")]
}

ael.Operation(ref.component("ios_server_scripts"), "serve_transcription_request") {
    title = "Serve transcription request"
    statement = "Accepts iOS audio upload, proxies it to mlx-audio, and returns Traditional Chinese JSON text."
    pre = ["The server process started and the mlx-audio backend is reachable."]
    post = ["The response contains converted transcript text or an error response."]
    errors = {backend_unavailable = "The proxy returns an error response without transcription.", opencc_unavailable = "The proxy returns the unconverted text."}
    satisfies = [ref.requirement("ios_server_proxy")]
}

ael.Flow("dictation_flow") {
    title = "Dictation flow"
    statement = "A held hotkey captures speech, a local or cloud engine transcribes it, post-processing runs, and text lands at the cursor."
    mode = "pipeline"
    trigger = ref.component("app_shell").operation("accept_dictation_gesture")
    steps = [
        ref.component("app_shell").operation("accept_dictation_gesture"),
        ref.component("audio_capture").operation("capture_dictation"),
        ref.component("dictation_engines").operation("transcribe_dictation"),
        ref.component("text_insertion").operation("insert_text")
    ]
    satisfies = [ref.requirement("dictation_to_cursor")]
}

ael.Flow("live_caption_flow") {
    title = "Live caption flow"
    statement = "Caption start feeds audio through VAD segmentation and recognition, then ordered post-processing updates the caption panel."
    mode = "pipeline"
    trigger = ref.component("live_captions").operation("start_captioning")
    steps = [
        ref.component("live_captions").operation("start_captioning"),
        ref.component("audio_capture").operation("capture_system_audio"),
        ref.component("live_captions").operation("recognize_utterance"),
        ref.component("post_processing").operation("apply_live_postprocessing")
    ]
    satisfies = [ref.requirement("live_captioning")]
    preserves = [ref.invariant("postprocess_order")]
}

ael.Flow("app_launch_flow") {
    title = "App launch flow"
    statement = "Launch migrates support storage, stamps defaults, configures the frozen root, and starts app services."
    mode = "pipeline"
    steps = [
        ref.component("app_config").operation("stamp_fresh_install_defaults"),
        ref.component("app_support").operation("migrate_support_root"),
        "Configure AppSupportPaths with the migrated root",
        "Construct engines, status bar, live caption manager, and settings"
    ]
    satisfies = [ref.requirement("app_support_continuity")]
    preserves = [ref.invariant("support_root_frozen")]
}

ael.Config(ref.component("app_config"), "dictation_engine") {
    title = "Dictation engine"
    statement = "Selects local, OpenAI, or Gemini transcription for dictation and persists across launches."
    set_at = "dynamic"
    values = ["local", "openai", "gemini"]
    default = "local"
}

ael.Config(ref.component("app_config"), "chinese_conversion") {
    title = "Chinese conversion"
    statement = "Enables OpenCC simplified-to-Traditional conversion for Chinese dictation and captions."
    set_at = "dynamic"
    values = ["true", "false"]
    default = "true"
}

ael.Config(ref.component("app_config"), "number_conversion") {
    title = "Number conversion"
    statement = "Enables inverse text normalization for Chinese and English spoken numbers."
    set_at = "dynamic"
    values = ["true", "false"]
    default = "true"
}

ael.Config(ref.component("app_config"), "punctuation_mode") {
    title = "Punctuation mode"
    statement = "Chooses soft, hard, or off Chinese inline punctuation cleanup after dictionary replacement."
    set_at = "dynamic"
    values = ["soft", "hard", "off"]
    default = "soft"
}

ael.Config(ref.component("app_config"), "live_caption_engine") {
    title = "Live caption engine"
    statement = "Chooses local on-device captions or OpenAI cloud-translated captions for the session only."
    description = "The value resets to local at each launch so a new launch never spends cloud credit silently."
    set_at = "dynamic"
    values = ["local", "cloudTranslate"]
    default = "local"
}

ael.Config(ref.component("app_config"), "text_polish_enabled") {
    title = "Text polish enabled"
    statement = "Enables the double-tap selection polish shortcut and gates auto-polish options."
    set_at = "dynamic"
    values = ["true", "false"]
    default = "true"
}

ael.Decision("single_support_root_decision") {
    title = "Single frozen support root"
    statement = "Every user-editable support file derives from one root frozen during launch preflight."
    rationale = "Consumers that resolved their own paths could diverge after migration and read or write different stores during one launch."
    governs = [ref.component("app_support"), ref.component("app_support").state("support_root"), ref.interface("support_directory_layout"), ref.invariant("support_root_frozen")]
    rejected_alternatives = {per_consumer_paths = "Separate path lookups would drift between migration, settings, and dictionary reload.", configure_lazily = "Configuring on first read let writers run before migration finished."}
}

ael.Decision("atomic_model_swap_decision") {
    title = "Swap models after successful load"
    statement = "The local engine loads a replacement model beside the current model and swaps only after success."
    rationale = "Dictation can keep working with the old model during a slow load and a failed or cancelled load never leaves the app without a model."
    governs = [ref.component("dictation_engines"), ref.component("dictation_engines").state("loaded_local_model"), ref.component("dictation_engines").operation("switch_local_model"), ref.invariant("atomic_local_model_switch")]
    rejected_alternatives = {unload_then_load = "A failed load would leave dictation with no model at all.", swap_from_main_thread = "Blocking loads froze the menu and overlays."}
}

ael.Decision("dictionary_hot_reload_decision") {
    title = "Reload dictionary by mtime"
    statement = "Dictionary entries are cached and reloaded when a stat call shows a new modification time before each transcription."
    rationale = "Users edit dictionary.txt outside the app, so edits must apply without restarting while the per-transcription cost stays one stat call."
    governs = [ref.component("post_processing"), ref.component("post_processing").state("dictionary_cache"), ref.component("post_processing").operation("replace_dictionary"), ref.interface("dictionary_file_format"), ref.invariant("custom_dictionary_hot_reload")]
    assumes = [ref.assumption("user_edits_support_files_externally")]
    rejected_alternatives = {fsevents_watcher = "A file watcher adds failure modes and misses edits during sleep or atomic saves.", reload_every_time = "Reparsing on every transcription wastes work when the file is unchanged."}
}

ael.Decision("asr_context_decision") {
    title = "Forward context prompt as system message"
    statement = "A single user-edited context prompt file is read on demand and passed as context to every local Qwen3-ASR transcription path."
    rationale = "Recognition can be guided with vocabulary before decoding, unlike dictionary replacement after the model already misheard the words. One shared file keeps dictation and captions consistent."
    governs = [ref.component("asr_context"), ref.component("asr_context").operation("current_prompt"), ref.component("asr_context").state("prompt_file"), ref.component("asr_context").state("cached_prompt"), ref.requirement("asr_context_prompt"), ref.invariant("asr_context_file_contract")]
    assumes = [ref.assumption("user_edits_support_files_externally")]
    rejected_alternatives = {dictionary_only = "Dictionary replacement cannot fix words the model misheared into another phrase and grows as an exhaustive list.", append_to_transcript = "Appending prompt text to output would pollute the user's transcript.", per_engine_prompt_files = "Separate prompt files per engine would drift and duplicate settings UI."}
}

ael.Decision("ordered_postprocessing_decision") {
    title = "Fixed-order deterministic post-processing"
    statement = "Post-processing stages run sequentially in a documented order with the user dictionary applied before punctuation cleanup."
    rationale = "Each stage is cheap and predictable, and a fixed order keeps dictionary targets from being rewritten by later normalization."
    governs = [ref.component("post_processing"), ref.component("post_processing").operation("apply_dictation_postprocessing"), ref.component("post_processing").operation("apply_live_postprocessing"), ref.invariant("postprocess_order")]
    rejected_alternatives = {parallel_stages = "Independent transforms over the same raw text would conflict on overlapping spans.", dictionary_at_start = "OpenCC and ITN would rewrite user target text after replacement."}
}

ael.Decision("live_completion_decision") {
    title = "Treat only EOS as complete"
    statement = "Live recognition inserts or commits text only when decoding ends at EOS, while token-capped output is incomplete."
    rationale = "A token-capped prefix is truncated speech; presenting it as final text would mislead users and lose the chance to recover the recording."
    governs = [ref.component("live_captions"), ref.component("live_captions").operation("recognize_utterance"), ref.invariant("live_recognition_complete_only")]
    rejected_alternatives = {accept_token_cap = "Truncated text would be inserted as if recognition had finished.", hide_incomplete = "Dropping the result silently loses the user's speech."}
}

ael.Decision("cloud_opt_in_decision") {
    title = "Cloud features are opt-in"
    statement = "Cloud transcription, translation, and cloud captions require explicit configuration and a per-session caption choice."
    rationale = "Audio and selections leave the machine only when users deliberately select a cloud engine and provide their own API key."
    governs = [ref.component("dictation_engines"), ref.component("polish_translation"), ref.component("live_captions"), ref.constraint("cloud_opt_in")]
    rejected_alternatives = {persist_caption_engine = "A persisted cloud caption choice could spend money on first launch.", implicit_env_keys = "Keys discovered from the environment would bypass the user's configuration and consent."}
}

ael.Decision("migration_symlink_decision") {
    title = "Leave legacy symlink after migration"
    statement = "Migration moves or reconciles legacy HushType storage into Lamitype and leaves HushType as a symlink to the new root."
    rationale = "Older builds and user scripts may still reference the HushType path, so the symlink preserves compatibility after the rename."
    governs = [ref.component("app_support"), ref.component("app_support").operation("migrate_support_root"), ref.interface("support_directory_layout"), ref.requirement("app_support_continuity")]
    rejected_alternatives = {delete_legacy = "Deleting the legacy path broke older builds and external references.", copy_only = "Copying without redirecting split future writes across two stores."}
}

ael.Assumption("opencc_binary_available") {
    title = "OpenCC binary is available"
    statement = "A bundled or Homebrew OpenCC executable and its s2twp data are present on the host."
    if_broken = "Traditional Chinese conversion is skipped and dictation returns simplified Chinese text without failing."
}

ael.Assumption("user_edits_support_files_externally") {
    title = "Users edit support files externally"
    statement = "Users edit dictionary and tuning files in external editors while the app keeps running."
    if_broken = "Reload-by-mtime sees no change and stale dictionary entries persist until restart."
}

# Ownership and anchors

impl.Bind(ref.component("app_shell")) {
    code = [impl.file("Sources/HushType/AppDelegate.swift", purpose = "Launch wiring, hotkey handling, and transcription dispatch"), impl.file("Sources/HushType/StatusBarController.swift", purpose = "Menu bar state and controls")]
}

impl.Bind(ref.component("asr_context")) {
    code = [impl.file("Sources/HushType/AsrContext.swift", purpose = "Context prompt reader and cache")]
}

impl.Bind(ref.component("audio_capture")) {
    code = [impl.file("Sources/HushType/AudioCaptureService.swift", purpose = "Mic capture lifecycle and limits")]
}

impl.Bind(ref.component("dictation_engines")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Engine protocol and local Qwen3 engine"), impl.file("Sources/HushType/LiveQwenRecognizer.swift", purpose = "Live recognition adaptation")]
}

impl.Bind(ref.component("post_processing")) {
    code = [impl.file("Sources/HushType/DictationPostProcessor.swift", purpose = "Ordered dictation post-processing"), impl.file("Sources/HushType/DictionaryReplacer.swift", purpose = "Dictionary hot reload and replacement")]
}

impl.Bind(ref.component("text_insertion")) {
    code = [impl.file("Sources/HushType/TextInserter.swift", purpose = "Cursor-focused text insertion")]
}

impl.Bind(ref.component("live_captions")) {
    code = [impl.file("Sources/HushType/LiveCaptionManager.swift", purpose = "Caption lifecycle and post-processing queue"), impl.file("Sources/HushType/LiveCaptionWorker.swift", purpose = "VAD and ASR worker actor"), impl.file("Sources/HushType/LocalQwen3Backend.swift", purpose = "Local caption backend adapter")]
}

impl.Bind(ref.component("polish_translation")) {
    code = [impl.file("Sources/HushType/TextPolisher.swift", purpose = "Foundation Models polish and validation"), impl.file("Sources/HushType/OpenAITranslateBackend.swift", purpose = "Cloud translation backend")]
}

impl.Bind(ref.component("settings_ui")) {
    code = [impl.file("Sources/HushType/Settings/DictationPane.swift", purpose = "Dictation settings and file rows"), impl.file("Sources/HushType/Settings/SettingsStatusModel.swift", purpose = "Settings status snapshots")]
}

impl.Bind(ref.component("app_support")) {
    code = [impl.file("Sources/HushType/AppSupportMigration.swift", purpose = "Support paths and legacy migration")]
}

impl.Bind(ref.component("app_config")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Preference storage and diagnostics")]
}

impl.Bind(ref.component("eval_mode")) {
    code = [impl.file("Sources/HushType/EvalMode/EvalStore.swift", purpose = "Isolated eval session storage")]
}

impl.Bind(ref.component("ios_server_scripts")) {
    owns = [impl.glob("scripts/**", purpose = "Python iOS server and rename-closure tooling")]
    code = [impl.file("scripts/ios_server.py", purpose = "HTTP proxy to mlx-audio"), impl.file("scripts/check_rename_closure.py", purpose = "Rename residue audit")]
}

impl.Bind(ref.component("app_shell").operation("accept_dictation_gesture")) {
    code = [impl.file("Sources/HushType/AppDelegate.swift", purpose = "TapArbiter and press admission")]
}

impl.Bind(ref.component("audio_capture").operation("capture_dictation")) {
    code = [impl.file("Sources/HushType/AudioCaptureService.swift", purpose = "Capture lifecycle")]
    verified_by = [impl.file("Tests/HushTypeTests/AudioCaptureServiceTests.swift", purpose = "Capture limits, errors, and cancellation")]
}

impl.Bind(ref.component("audio_capture").operation("capture_system_audio")) {
    code = [impl.file("Sources/HushType/SystemAudioSource.swift", purpose = "ScreenCaptureKit system audio source")]
    unverified = [impl.Gap {reason = "No automated test captures real ScreenCaptureKit audio from a running app."}]
}

impl.Bind(ref.component("dictation_engines").operation("load_local_model")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Qwen3TranscriptionEngine load")]
    verified_by = [impl.file("Tests/HushTypeTests/TranscriptionEngineLoadEpochTests.swift", purpose = "Load epoch and pending load fencing")]
    unverified = [impl.Gap {reason = "No unit test loads real model weights; epoch tests use a stub model."}]
}

impl.Bind(ref.component("dictation_engines").operation("switch_local_model")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Atomic model swap")]
    verified_by = [impl.file("Tests/HushTypeTests/LocalModelSwitchTests.swift", purpose = "Switch atomicity and cancellation"), impl.file("Tests/HushTypeTests/LocalModelSwitchIntegrationTests.swift", purpose = "Model switch integration")]
}

impl.Bind(ref.component("dictation_engines").operation("unload_local_model")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Unload and generation fencing")]
}

impl.Bind(ref.component("dictation_engines").operation("transcribe_dictation")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Engine transcribe call")]
    verified_by = [impl.file("Tests/HushTypeTests/LocalASRIntegrationTests.swift", purpose = "Local ASR transcription integration"), impl.file("Tests/HushTypeTests/CloudDictationIntegrationTests.swift", purpose = "Cloud engine error and response handling")]
    unverified = [impl.Gap {reason = "No test drives the complete hotkey-to-cursor dictation flow."}]
}

impl.Bind(ref.component("post_processing").operation("apply_dictation_postprocessing")) {
    code = [impl.file("Sources/HushType/DictationPostProcessor.swift", purpose = "Ordered pipeline")]
    verified_by = [impl.file("Tests/HushTypeTests/DictationPostProcessorTests.swift", purpose = "Stage ordering and feature gates"), impl.file("Tests/HushTypeTests/ChineseConverterTests.swift", purpose = "OpenCC conversion behavior")]
}

impl.Bind(ref.component("post_processing").operation("apply_live_postprocessing")) {
    code = [impl.file("Sources/HushType/LiveCaptionManager.swift", purpose = "Caption post-processing queue")]
    unverified = [impl.Gap {reason = "No test asserts filler filtering and dictionary order on committed caption segments."}]
}

impl.Bind(ref.component("post_processing").operation("replace_dictionary")) {
    code = [impl.file("Sources/HushType/DictionaryReplacer.swift", purpose = "Dictionary matching")]
    verified_by = [impl.file("Tests/HushTypeTests/DictionaryReplacerTests.swift", purpose = "Hot reload, comments, longest match, and single pass")]
}

impl.Bind(ref.component("text_insertion").operation("insert_text")) {
    code = [impl.file("Sources/HushType/TextInserter.swift", purpose = "Insertion and focus restoration")]
    verified_by = [impl.file("Tests/HushTypeTests/LiveInsertionTargetTests.swift", purpose = "Insertion target handling"), impl.file("Tests/HushTypeTests/LivePasteGateTests.swift", purpose = "Paste denial rules")]
}

impl.Bind(ref.component("live_captions").operation("start_captioning")) {
    code = [impl.file("Sources/HushType/LiveCaptionManager.swift", purpose = "Caption start and lifecycle")]
    verified_by = [impl.file("Tests/HushTypeTests/LiveCaptionManagerRestartTests.swift", purpose = "Start, stop, and restart lifecycle")]
}

impl.Bind(ref.component("live_captions").operation("stop_captioning")) {
    code = [impl.file("Sources/HushType/LiveCaptionManager.swift", purpose = "Caption teardown and timers")]
    verified_by = [impl.file("Tests/HushTypeTests/LiveCaptionManagerRestartTests.swift", purpose = "Teardown barrier and restart safety")]
}

impl.Bind(ref.component("live_captions").operation("recognize_utterance")) {
    code = [impl.file("Sources/HushType/LiveCaptionWorker.swift", purpose = "VAD segmentation and emit"), impl.file("Sources/HushType/LiveQwenRecognizer.swift", purpose = "Live recognition completion metadata")]
    verified_by = [impl.file("Tests/HushTypeTests/LiveQwenIntegrationTests.swift", purpose = "Live recognition integration"), impl.file("Tests/HushTypeTests/LocalLiveDictationTests.swift", purpose = "Local live dictation flow")]
    unverified = [impl.Gap {reason = "No test asserts an incomplete recognition keeps the recording and inserts nothing."}]
}

impl.Bind(ref.component("polish_translation").operation("polish_selection")) {
    code = [impl.file("Sources/HushType/TextPolisher.swift", purpose = "Polish entry point and validation")]
    verified_by = [impl.file("Tests/HushTypeTests/TextPolisherContractTests.swift", purpose = "Polish contract and validation reruns")]
    unverified = [impl.Gap {reason = "No test runs real Foundation Models polish on a macOS 26 host."}]
}

impl.Bind(ref.component("polish_translation").operation("translate_selection")) {
    code = [impl.file("Sources/HushType/OpenAITranslateBackend.swift", purpose = "Cloud translation request")]
    verified_by = [impl.file("Tests/HushTypeTests/TranslationManagerTests.swift", purpose = "Translation request and error handling")]
}

impl.Bind(ref.component("app_support").operation("migrate_support_root")) {
    code = [impl.file("Sources/HushType/AppSupportMigration.swift", purpose = "Migration state machine")]
    verified_by = [impl.file("Tests/HushTypeTests/AppSupportMigrationTests.swift", purpose = "Migration cases and failure categories")]
}

impl.Bind(ref.component("app_config").operation("stamp_fresh_install_defaults")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Fresh-install defaults profile")]
    verified_by = [impl.file("Tests/HushTypeTests/FreshInstallDefaultsTests.swift", purpose = "Fresh install versus upgrade defaults")]
}

impl.Bind(ref.component("settings_ui").operation("open_user_file")) {
    code = [impl.file("Sources/HushType/Settings/DictationPane.swift", purpose = "Dictionary FileSettingRow")]
    verified_by = [impl.file("Tests/HushTypeTests/SettingsPanesSnapshotTests.swift", purpose = "Settings pane snapshot coverage")]
    unverified = [impl.Gap {reason = "No test invokes the Open button and asserts the selected file opens."}]
}

impl.Bind(ref.component("eval_mode").operation("record_eval_sample")) {
    code = [impl.file("Sources/HushType/EvalMode/EvalStore.swift", purpose = "Eval sample persistence")]
    verified_by = [impl.file("Tests/HushTypeTests/EvalStoreTests.swift", purpose = "Eval store behavior")]
}

impl.Bind(ref.component("ios_server_scripts").operation("serve_transcription_request")) {
    code = [impl.file("scripts/ios_server.py", purpose = "HTTP POST handler and OpenCC conversion")]
    unverified = [impl.Gap {reason = "No automated test sends HTTP audio to scripts/ios_server.py."}]
}

impl.Bind(ref.interface("dictionary_file_format")) {
    code = [impl.file("Sources/HushType/DictionaryReplacer.swift", purpose = "Parser and matching semantics")]
}

impl.Bind(ref.interface("support_directory_layout")) {
    code = [impl.file("Sources/HushType/AppSupportMigration.swift", purpose = "Root layout and legacy symlink")]
}

impl.Bind(ref.interface("ios_server_http")) {
    code = [impl.file("scripts/ios_server.py", purpose = "HTTP endpoints")]
}

impl.Bind(ref.component("app_support").state("support_root")) {
    code = [impl.file("Sources/HushType/AppSupportMigration.swift", purpose = "Frozen root configuration")]
}

impl.Bind(ref.component("app_support").state("dictionary_file")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Dictionary file URL")]
}

impl.Bind(ref.component("app_config").state("user_defaults")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "UserDefaults accessors")]
}

impl.Bind(ref.component("dictation_engines").state("loaded_local_model")) {
    code = [impl.file("Sources/HushType/TranscriptionEngine.swift", purpose = "Locked model and generation state")]
}

impl.Bind(ref.component("post_processing").state("dictionary_cache")) {
    code = [impl.file("Sources/HushType/DictionaryReplacer.swift", purpose = "Cached entries and mtime")]
}

impl.Bind(ref.component("asr_context").state("prompt_file")) {
    code = [impl.file("Sources/HushType/AsrContext.swift", purpose = "Prompt file URL and contents")]
}

impl.Bind(ref.component("asr_context").state("cached_prompt")) {
    code = [impl.file("Sources/HushType/AsrContext.swift", purpose = "Cached parsed prompt and mtime")]
}

impl.Bind(ref.component("asr_context").operation("current_prompt")) {
    code = [impl.file("Sources/HushType/AsrContext.swift", purpose = "current() reader and mtime reload")]
    verified_by = [impl.file("Tests/HushTypeTests/ContextPromptTests.swift", purpose = "Missing, comments, mtime reload, deletion clearing, and 500-character cap")]
}

impl.Bind(ref.component("app_config").config("dictation_engine")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Dictation engine preference")]
}

impl.Bind(ref.component("app_config").config("chinese_conversion")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Chinese conversion preference")]
}

impl.Bind(ref.component("app_config").config("number_conversion")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Number conversion preference")]
}

impl.Bind(ref.component("app_config").config("punctuation_mode")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Punctuation mode preference")]
}

impl.Bind(ref.component("app_config").config("live_caption_engine")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Session-only caption engine")]
}

impl.Bind(ref.component("app_config").config("text_polish_enabled")) {
    code = [impl.file("Sources/HushType/AppConfig.swift", purpose = "Text polish preference")]
}

impl.Bind(ref.flow("dictation_flow")) {
    code = [impl.file("Sources/HushType/AppDelegate.swift", purpose = "Dictation dispatch from press to insertion")]

}

impl.Bind(ref.flow("live_caption_flow")) {
    code = [impl.file("Sources/HushType/LiveCaptionManager.swift", purpose = "Caption pipeline orchestration")]
    verified_by = [impl.file("Tests/HushTypeTests/LiveCaptionManagerRestartTests.swift", purpose = "Caption lifecycle coverage")]

}

impl.Bind(ref.flow("app_launch_flow")) {
    code = [impl.file("Sources/HushType/AppDelegate.swift", purpose = "Launch preflight sequence")]
    verified_by = [impl.file("Tests/HushTypeTests/AppSupportMigrationTests.swift", purpose = "Migration outcome matrix")]

}

impl.Bind(ref.requirement("asr_context_prompt")) {
    verified_by = [impl.file("Tests/HushTypeTests/ContextPromptTests.swift", purpose = "Reader semantics"), impl.file("Tests/HushTypeTests/DecoderParityTests.swift", purpose = "Same context passed to standard and live decoder paths")]
    unverified = [impl.Gap {reason = "DecoderParityTests is opt-in and needs macOS model weights; no sandbox test proves accuracy improves with context."}]
}

impl.Bind(ref.requirement("dictation_to_cursor")) {
    verified_by = [impl.file("Tests/HushTypeTests/AudioCaptureServiceTests.swift", purpose = "Capture behavior"), impl.file("Tests/HushTypeTests/DictationPostProcessorTests.swift", purpose = "Post-processing behavior"), impl.file("Tests/HushTypeTests/LocalASRIntegrationTests.swift", purpose = "Local transcription integration")]
    unverified = [impl.Gap {reason = "No test drives hotkey press through cursor insertion end to end."}]
}

impl.Bind(ref.requirement("live_captioning")) {
    verified_by = [impl.file("Tests/HushTypeTests/LocalLiveDictationTests.swift", purpose = "Local live dictation behavior"), impl.file("Tests/HushTypeTests/LiveCaptionManagerRestartTests.swift", purpose = "Caption lifecycle")]
    unverified = [impl.Gap {reason = "No automated test covers cloud caption watchdog auto-stop and billing caps end to end."}]
}

impl.Bind(ref.requirement("text_polish")) {
    verified_by = [impl.file("Tests/HushTypeTests/TextPolisherContractTests.swift", purpose = "Polish validation contract")]
    unverified = [impl.Gap {reason = "Real Foundation Models polish is unavailable outside a macOS 26 host."}]
}

impl.Bind(ref.requirement("text_translation")) {
    verified_by = [impl.file("Tests/HushTypeTests/TranslationManagerTests.swift", purpose = "Translation flow and errors")]
    unverified = [impl.Gap {reason = "No test reads the translation card insertion into a target app."}]
}

impl.Bind(ref.requirement("custom_dictionary")) {
    verified_by = [impl.file("Tests/HushTypeTests/DictionaryReplacerTests.swift", purpose = "Dictionary semantics and hot reload")]
}

impl.Bind(ref.requirement("eval_mode_review")) {
    verified_by = [impl.file("Tests/HushTypeTests/EvalStoreTests.swift", purpose = "Eval session storage"), impl.file("Tests/HushTypeTests/EvalExportTests.swift", purpose = "Eval export output")]
    unverified = [impl.Gap {reason = "No snapshot test covers the complete eval window workflow."}]
}

impl.Bind(ref.requirement("ios_server_proxy")) {
    unverified = [impl.Gap {reason = "No automated test exercises scripts/ios_server.py over HTTP."}]
}

impl.Bind(ref.requirement("app_support_continuity")) {
    verified_by = [impl.file("Tests/HushTypeTests/AppSupportMigrationTests.swift", purpose = "Migration matrix and legacy compatibility")]
}

impl.Bind(ref.invariant("asr_context_file_contract")) {
    verified_by = [impl.file("Tests/HushTypeTests/ContextPromptTests.swift", purpose = "Comment filtering, mtime reload, deletion, and truncation")]
    unverified = [impl.Gap {reason = "No test asserts the truncation warning log."}]
}

impl.Bind(ref.invariant("postprocess_order")) {
    verified_by = [impl.file("Tests/HushTypeTests/DictationPostProcessorTests.swift", purpose = "Stage order and gating")]
    unverified = [impl.Gap {reason = "No test asserts the order against a real opencc binary; converter tests exercise the wire protocol."}]
}

impl.Bind(ref.invariant("custom_dictionary_hot_reload")) {
    verified_by = [impl.file("Tests/HushTypeTests/DictionaryReplacerTests.swift", purpose = "Mtime reload and deletion clearing")]
}

impl.Bind(ref.invariant("atomic_local_model_switch")) {
    verified_by = [impl.file("Tests/HushTypeTests/TranscriptionEngineLoadEpochTests.swift", purpose = "Generation fencing and pending loads"), impl.file("Tests/HushTypeTests/LocalModelSwitchTests.swift", purpose = "Switch success, failure, and cancel")]
    unverified = [impl.Gap {reason = "Tests use a stub model, so real weight loading cancellation stays unproven."}]
}

impl.Bind(ref.invariant("support_root_frozen")) {
    verified_by = [impl.file("Tests/HushTypeTests/AppSupportMigrationTests.swift", purpose = "Root selection and migration outcomes")]
    unverified = [impl.Gap {reason = "No test asserts the precondition failure when the root is reconfigured."}]
}

impl.Bind(ref.invariant("live_recognition_complete_only")) {
    verified_by = [impl.file("Tests/HushTypeTests/LiveQwenIntegrationTests.swift", purpose = "Live recognition completion metadata"), impl.file("Tests/HushTypeTests/LocalLiveDictationTests.swift", purpose = "Live dictation recovery behavior")]
    unverified = [impl.Gap {reason = "No test asserts a token-capped decode never yields a complete recognition result."}]
}

impl.Bind(ref.constraint("macos_app_platform")) {
    unverified = [impl.Gap {reason = "Platform version gating is enforced by package metadata and not by a unit test."}]
}

impl.Bind(ref.constraint("single_support_root")) {
    verified_by = [impl.file("Tests/HushTypeTests/AppSupportMigrationTests.swift", purpose = "Root configuration after migration")]
    unverified = [impl.Gap {reason = "No test asserts every consumer reads the frozen root after configuration."}]
}

impl.Bind(ref.constraint("cloud_opt_in")) {
    verified_by = [impl.file("Tests/HushTypeTests/CloudDictationPolicyTests.swift", purpose = "Cloud dictation consent policy"), impl.file("Tests/HushTypeTests/CloudSettingsTests.swift", purpose = "Cloud key and settings behavior")]
    unverified = [impl.Gap {reason = "No test asserts the session-only caption engine resets on every launch."}]
}

impl.Bind(ref.constraint("local_on_device_inference")) {
    unverified = [impl.Gap {reason = "No test inspects network traffic during local transcription; tests cover that no cloud engine is selected."}]
}
