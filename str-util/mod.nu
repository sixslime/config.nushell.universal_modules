
export def "str capture" [
    start: string,
    end: string,
    func: closure,
    --escape (-e): string,
    --keep-inside-escape (-i),
    --keep-outside-escape (-o),
    --keep-container (-c),
]: string -> any {
    let text = $in;
    let keep = {
        escape: {
            inside: $keep_inside_escape
            outside: $keep_outside_escape
        },
        container: $keep_container,
    };
    getCaptureSegments $text {start: $start, end: $end, escape: $escape} $keep
    | each {|segment|
        if $segment.isCaptured {
            $segment.text | do $func
        } else {
            $segment.text
        }
    }
    | str join
}

def getCaptureSegments [
    text: string, 
    capture: record<start: string, end: string>,
    preserve: record<escape: record<inside: bool, outside: bool>, container: bool>
]: nothing -> list<record<text:string, isCaptured:bool>> {
    mut textBuffer: string = $text;
    mut segments: list<record<text:string, isCaptured:bool>> = [{
        text: '',
        isCaptured: false,
    }];
    mut captureStarted = false;
    mut noRemainingEscapes = false;
    let lengths = {
        escape: (if $capture.escape? != null {
            $capture.escape | str length -g;
        } else {
            0
        }),
        start: ($capture.start | str length -g),
        end: ($capture.end | str length -g),
    };
    loop {
        let lastSegment = $segments | last;
        let nextIndexOf = {
            escape: (if ($noRemainingEscapes == false) and ($capture.escape? != null) {
                $textBuffer | str index-of $capture.escape -g
            } else {
                $noRemainingEscapes = true;
                -1
            }),
            capture: ($textBuffer | str index-of -g (if $captureStarted {
                $capture.end
            } else {
                $capture.start
            })),
        };
        if $nextIndexOf.capture == -1 {
            $segments = $segments | append {
                text: (if $capture.escape? == null {
                    $textBuffer
                } else {
                    $textBuffer | str replace -a $capture.escape ''
                }),
                isCaptured: false,
            };
            break;
        };
        if ($nextIndexOf.escape != -1) and ($nextIndexOf.escape < $nextIndexOf.capture) {
            let escapedCharIndex = ($nextIndexOf.escape + $lengths.escape);
            let cutoffIndex = (
                let preserveThisEscape = $preserve.escape
                | get (if $captureStarted { 'inside' } else { 'outside' });
                if $preserveThisEscape {
                    $escapedCharIndex
                } else {
                    $nextIndexOf.escape
                }
            ) - 1;
            let segmentAppendText = [
                ($textBuffer | str substring -g ..$cutoffIndex)
                ($textBuffer | str substring -g $escapedCharIndex..$escapedCharIndex),
            ] | str join;
            # create new segment if mismatched capture state (or no segment exists):
            if ($lastSegment.isCaptured != $captureStarted) {
                $segments = $segments | append {
                    text: '',
                    isCaptured: $captureStarted,
                };
            };
            $segments = $segments
            | slice ..-2
            | append ($segments | last | update text { [$in, $segmentAppendText] | str join })
            $textBuffer = $textBuffer | str substring -g ($escapedCharIndex + 1)..;
            continue;
        };
        if $captureStarted {
            $captureStarted = false;
            let capturedText = $textBuffer | str substring -g ..($nextIndexOf.capture - 1);
            let continueIndex = ($nextIndexOf.capture + $lengths.end);
            $segments = $segments
            | if $lastSegment.isCaptured {
                slice ..-2
                | append ($lastSegment | update text { [$in, $capturedText] | str join })
            } else {
                append {
                    text: $capturedText,
                    isCaptured: true,
                }
            }
            if $preserve.container {
                $segments = $segments | append {
                    text: $capture.end,
                    isCaptured: false,
                };
            };
            $textBuffer = $textBuffer | str substring -g ($continueIndex)..;
        } else {
            $captureStarted = true;
            let capturedText = if ($nextIndexOf.capture > 0) {
                $textBuffer | str substring -g ..($nextIndexOf.capture - 1)
            } else { '' };
            let continueIndex = ($nextIndexOf.capture + $lengths.start);
            if ($capturedText | is-not-empty) {
                $segments = $segments
                | if not $lastSegment.isCaptured {
                    slice ..-2
                    | append ($lastSegment | update text { [$in, $capturedText] | str join })
                } else {
                    append {
                        text: $capturedText,
                        isCaptured: false,
                    }
                }
            }
            if $preserve.container {
                $segments = $segments | append {
                    text: $capture.start,
                    isCaptured: false,
                };
            };
            $textBuffer = $textBuffer | str substring -g ($continueIndex)..;
        };
    };
    $segments
}