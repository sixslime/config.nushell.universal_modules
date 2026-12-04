
use ../ergo *;
use lib.nu *;
use ../str-util [
    "str capture"
];

const LICENSE_DIR = path self ./licenses;

export def get-upstream []: nothing -> oneof<nothing, string> {
    getUpstream
}

export def get-submodules [--recursive (-r)]: nothing -> table<modulePath: string, cdPath: string> {
    getSubmodules $recursive
}

export def get-branch []: nothing -> string {
    getBranch
}

export def rev-compare [
    from: string,
    to: string,
    --verbose (-v),
]: nothing -> record {
    revCompare $from $to --verbose=$verbose
}

export def get-diff [from: string= 'HEAD', to?: string]: nothing -> oneof<nothing, record<changes: list<string>, summary: string>> {
    getDiff $from $to
}

export def get-toplevel []: nothing -> string {
    ^git rev-parse --show-toplevel
}

export def chmod [
    path: string,
    xflag = true,
] {
    let chmodArg = if $xflag { "+x" } else { "-x" };
    ^git add --chmod ($chmodArg) $path
}

export def init [
    --upstream (-u): string,
    --license (-l): string,
] {
    let allLicenseNames = ["none"] | append (ls $LICENSE_DIR | where type == 'file' | get name | each { path basename });
    if ($license | is-not-empty) and ($license not-in $allLicenseNames) {
        print $"(ansi red)\"($license)\" is not a valid license identifier.";
        print $"available options are:";
        print ($allLicenseNames | each {$"- ($in)"} | to text);
        print -n (ansi reset);
        return;
    }
    if not ('.git' | path exists) {
        ^git init;
    }
    if (^git branch | is-not-empty) {
        print "this repo is already initialized (has existing branches)."
        return;
    };
    let upstream = $upstream | default {
        input "Set upstream (leave blank for none): "
    };
    let license = $license | default {
        let options = ["none"]
        | append (ls $LICENSE_DIR | get name | each { path basename });
        $options | input list -f "Choose a license for this repository:"
    };
    let licenseSavePath: oneof<nothing, string> = match $license {
        "none" => null,
        "unlicense" => "UNLICENSE.md",
        _ => "LICENSE"
    };
    if ($licenseSavePath | is-not-empty) {
        open ($LICENSE_DIR | path join $license)
        | str capture '||' '||' {
            let field = $in;
            ignore | input $"Enter license field '($field)': "
        }
        | save (pwd | path join $licenseSavePath);
    };
    if (glob ** -e ['**/.git/**'] -D | is-empty) {
        const ghostFilename = "init.ghost";
        "(placeholder init commit content)" | save $ghostFilename
        ^git add -A;
        ^git commit -am "init (ghost)";
        rm $ghostFilename;
    };
    ^git add -A;
    ^git commit -am init;
    ^git branch -M main;
    if ($upstream | is-not-empty) {
        ^git remote add origin $upstream;
        ^git push -u origin main;
    };
}
