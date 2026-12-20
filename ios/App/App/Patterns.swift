import Foundation

// Generated from src/analyzer/patterns.ts. Keep both in sync.
struct ErrorPattern {
    let id: String
    let n: String
    let lang: String
    let app: String?
    let re: NSRegularExpression
    let need: NSRegularExpression?
    let dep: Int?
    let s: String
    let y: String
    let f: [Fix]
    let a: [String]
    let u: String?
}

func clRegex(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
    do { return try NSRegularExpression(pattern: pattern, options: options) }
    catch { fatalError("Bad regex in CrashLens patterns: \(error)") }
}

func clOptRegex(_ pattern: String) -> NSRegularExpression? {
    guard !pattern.isEmpty else { return nil }
    return clRegex(pattern)
}

let P: [ErrorPattern] = [
    ErrorPattern(id: #"mc-lwjgl"#, n: #"LWJGL library failed to load"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"lwjgl"#, [.caseInsensitive]), need: clRegex(#"NoClassDefFoundError|ClassNotFoundException|UnsatisfiedLinkError|Failed to locate library"#), dep: 1,
        s: #"Minecraft tried to use an LWJGL (graphics/windowing) class or native library that wasn't available at runtime."#,
        y: #"The launcher, loader or a mod expects a different LWJGL version than the one on the classpath, or the LWJGL natives weren't extracted."#,
        f: [
            Fix(t: #"Check the LWJGL version"#, d: #"Medium"#, r: #"Low"#, w: #"Compare the LWJGL version your Minecraft version ships with against the one your launcher or a mod provides."#, c: nil),
            Fix(t: #"Verify the Java runtime"#, d: #"Easy"#, r: #"Low"#, w: #"Use the Java version your Minecraft version requires."#, c: #"java -version"#),
            Fix(t: #"Regenerate the instance"#, d: #"Easy"#, r: #"Medium"#, w: #"Recreate the instance so libraries and natives are downloaded again. Back up your saves first."#, c: nil),
        ],
        a: [#"Don't drop LWJGL jars from random sources into the mods folder."#],
        u: nil)
    ErrorPattern(id: #"mc-mixin"#, n: #"Mixin failed to apply"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"Mixin apply failed|MixinApplyError|InvalidInjectionException|MixinTransformerError|Critical injection failure|InjectionError"#), need: nil, dep: 1,
        s: #"A Mixin (a bytecode patch that a mod applies to game code) failed to apply."#,
        y: #"The mod was probably built for a different Minecraft version, or two mods patch the same method."#,
        f: [
            Fix(t: #"Identify the mod named in the log"#, d: #"Easy"#, r: #"Low"#, w: #"Look for a mixin config name such as modid.mixins.json, or a mod package in the stack trace."#, c: nil),
            Fix(t: #"Update or remove the suspect mod"#, d: #"Easy"#, r: #"Low"#, w: #"Use the build made for your exact Minecraft version, and update your loader and Fabric API / Forge."#, c: nil),
            Fix(t: #"Bisect your mods"#, d: #"Medium"#, r: #"Low"#, w: #"Remove half of the mods, test, and repeat until the crash stops."#, c: nil),
        ],
        a: [#"Don't assume the named mod is the only culprit; the conflict may involve two mods."#],
        u: nil)
    ErrorPattern(id: #"mc-deps"#, n: #"Missing or incompatible mod dependency"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"Mod resolution failed|Incompatible mods found|Unmet dependency|mandatory dependencies|requires (?:any )?version|depends on"#, [.caseInsensitive]), need: nil, dep: 1,
        s: #"The mod loader refused to start because a mod needs a dependency that is missing or the wrong version."#,
        y: #"A required library mod (for example Fabric API) is absent, or its version doesn't match what a mod asks for."#,
        f: [
            Fix(t: #"Install the missing dependency"#, d: #"Easy"#, r: #"Low"#, w: #"Read the line that says what is required and add that mod for your Minecraft version."#, c: nil),
            Fix(t: #"Match versions"#, d: #"Easy"#, r: #"Low"#, w: #"Make sure loader, dependencies and mods all target the same Minecraft version."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"mc-forge"#, n: #"Forge/NeoForge mod loading failed"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"ModLoadingException|LoadingFailedException|Mod loading has failed"#), need: nil, dep: 1,
        s: #"Forge or NeoForge stopped loading because one or more mods reported a problem."#,
        y: #"A mod is built for a different Minecraft or loader version, or a mod it needs is missing."#,
        f: [
            Fix(t: #"Read the first mod error listed"#, d: #"Easy"#, r: #"Low"#, w: #"The loader names the mod and the reason; fix that one first, then rerun."#, c: nil),
            Fix(t: #"Match mod and loader versions"#, d: #"Medium"#, r: #"Low"#, w: #"Check that Minecraft, the loader and every mod target compatible versions."#, c: nil),
        ],
        a: [#"Don't update only some of the mods; keep Minecraft, loader and mods compatible."#],
        u: nil)
    ErrorPattern(id: #"mc-opengl"#, n: #"OpenGL/GLFW graphics failure"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"GLFW error \d+|Pixel format not accelerated|OpenGL error|No OpenGL context|GL_INVALID_[A-Z_]+"#), need: nil, dep: nil,
        s: #"Minecraft couldn't create or use an OpenGL context for rendering."#,
        y: #"Usually an outdated or missing graphics driver, the wrong GPU being used, or a rendering mod or shader pack misbehaving."#,
        f: [
            Fix(t: #"Update your graphics driver"#, d: #"Easy"#, r: #"Low"#, w: #"Install the latest driver from your GPU vendor."#, c: nil),
            Fix(t: #"Use the dedicated GPU"#, d: #"Medium"#, r: #"Low"#, w: #"On laptops, set the launcher or Java executable to the high-performance GPU in system graphics settings."#, c: nil),
            Fix(t: #"Test without shaders and rendering mods"#, d: #"Easy"#, r: #"Low"#, w: #"Disable shader packs and mods such as Iris or Sodium to see whether one triggers it."#, c: nil),
        ],
        a: [#"Don't reinstall Java for a graphics driver problem."#],
        u: nil)
    ErrorPattern(id: #"mc-plugin"#, n: #"Server plugin failed to load"#, lang: #"Java"#, app: #"Minecraft"#,
        re: clRegex(#"UnknownDependencyException|InvalidPluginException|InvalidDescriptionException|Could not load '[^']+'|Error occurred while enabling"#), need: nil, dep: 1,
        s: #"The server (Paper, Spigot or Bukkit) could not load or enable a plugin."#,
        y: #"The plugin needs another plugin that isn't installed, targets a different server version, or has a broken plugin.yml."#,
        f: [
            Fix(t: #"Install the missing dependency plugin"#, d: #"Easy"#, r: #"Low"#, w: #"Look for the plugin named after UnknownDependencyException and install it."#, c: nil),
            Fix(t: #"Check plugin and server versions"#, d: #"Easy"#, r: #"Low"#, w: #"Use a plugin build that supports your server version and Java version."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-ver"#, n: #"Java version too old"#, lang: #"Java"#, app: nil,
        re: clRegex(#"UnsupportedClassVersionError|class file version \d+|compiled by a more recent version of the Java Runtime"#), need: nil, dep: nil,
        s: #"A class was compiled for a newer Java version than the one running it."#,
        y: #"The runtime is older than the one the software was built for."#,
        f: [
            Fix(t: #"Check the active Java version"#, d: #"Easy"#, r: #"Low"#, w: #"Confirm which Java is actually used."#, c: #"java -version"#),
            Fix(t: #"Install a matching JDK"#, d: #"Easy"#, r: #"Low"#, w: #"Minecraft 1.20.5 and newer needs Java 21; 1.18 to 1.20.4 needs Java 17. Point your launcher at it."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-ncdfe"#, n: #"NoClassDefFoundError"#, lang: #"Java"#, app: nil,
        re: clRegex(#"NoClassDefFoundError"#), need: nil, dep: 1,
        s: #"The JVM tried to load a class that was available when the code was compiled but not at runtime."#,
        y: #"A dependency is missing from the classpath, has a different version, or failed to initialize earlier."#,
        f: [
            Fix(t: #"Check the dependency and its version"#, d: #"Medium"#, r: #"Low"#, w: #"Find which library holds the class named in the log and confirm it is on the runtime classpath."#, c: nil),
            Fix(t: #"Look for an earlier failure"#, d: #"Easy"#, r: #"Low"#, w: #"A static initializer that failed once makes later loads fail with this error."#, c: nil),
        ],
        a: [#"Don't only add the jar to the compile classpath; the runtime classpath is what matters."#],
        u: #"https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/NoClassDefFoundError.html"#)
    ErrorPattern(id: #"java-cnfe"#, n: #"ClassNotFoundException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"ClassNotFoundException"#), need: nil, dep: 1,
        s: #"The JVM looked up a class by name and couldn't find it."#,
        y: #"The library that contains the class isn't on the classpath, or the name is misspelled."#,
        f: [
            Fix(t: #"Verify the dependency is present"#, d: #"Medium"#, r: #"Low"#, w: #"Search your build output or dependency list for the class named in the log."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-npe"#, n: #"NullPointerException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"NullPointerException"#), need: nil, dep: nil,
        s: #"Code used a reference that was null."#,
        y: #"A value was never set, or a lookup returned nothing. Newer Java versions name the null variable in the message."#,
        f: [
            Fix(t: #"Open the top frame in your own code"#, d: #"Easy"#, r: #"Low"#, w: #"That line dereferenced the null value; check what feeds it."#, c: nil),
            Fix(t: #"Read the helpful message"#, d: #"Easy"#, r: #"Low"#, w: #"Look for text like: because "x" is null."#, c: nil),
        ],
        a: [],
        u: #"https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/NullPointerException.html"#)
    ErrorPattern(id: #"java-oom"#, n: #"OutOfMemoryError"#, lang: #"Java"#, app: nil,
        re: clRegex(#"OutOfMemoryError"#), need: nil, dep: nil,
        s: #"The JVM ran out of memory for the requested allocation."#,
        y: #"The heap limit is too low for the workload, or something keeps references and leaks memory."#,
        f: [
            Fix(t: #"Raise the heap limit"#, d: #"Easy"#, r: #"Low"#, w: #"Set a larger -Xmx value in your JVM arguments or launcher memory slider."#, c: #"-Xmx4G"#),
            Fix(t: #"Look for a leak"#, d: #"Hard"#, r: #"Low"#, w: #"If memory grows over time, take a heap dump and inspect what holds the objects."#, c: nil),
        ],
        a: [#"Don't keep raising the heap endlessly; a leak will still fill it."#],
        u: #"https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/OutOfMemoryError.html"#)
    ErrorPattern(id: #"java-so"#, n: #"StackOverflowError"#, lang: #"Java"#, app: nil,
        re: clRegex(#"StackOverflowError"#), need: nil, dep: nil,
        s: #"Method calls nested too deeply."#,
        y: #"Usually unbounded recursion; the repeated frames in the trace show the loop."#,
        f: [
            Fix(t: #"Find the repeating frames"#, d: #"Easy"#, r: #"Low"#, w: #"The same few methods repeat; one of them lacks a working base case."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-mnf"#, n: #"ModuleNotFoundError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"No module named '([^']+)'"#), need: nil, dep: nil,
        s: #"Python couldn't find the module '$1' in the current environment."#,
        y: #"It isn't installed in the interpreter you are running, or you're in a different virtual environment. The pip package name can differ from the module name."#,
        f: [
            Fix(t: #"Install it with the same interpreter"#, d: #"Easy"#, r: #"Low"#, w: #"Using python -m pip ensures pip matches the interpreter."#, c: #"python -m pip install $1"#),
            Fix(t: #"Check the active environment"#, d: #"Easy"#, r: #"Low"#, w: #"Confirm which Python is running."#, c: #"python -c "import sys; print(sys.executable)""#),
        ],
        a: [#"Don't use sudo pip to fix this; use a virtual environment."#],
        u: #"https://docs.python.org/3/library/exceptions.html#ModuleNotFoundError"#)
    ErrorPattern(id: #"py-key"#, n: #"KeyError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"KeyError: (.+)"#), need: nil, dep: nil,
        s: #"A dictionary lookup used the key $1, which isn't present."#,
        y: #"The data doesn't contain that key, or the key's type or spelling differs."#,
        f: [
            Fix(t: #"Print the available keys"#, d: #"Easy"#, r: #"Low"#, w: #"Inspect what the dictionary really contains before the failing line."#, c: nil),
            Fix(t: #"Use .get() with a default"#, d: #"Easy"#, r: #"Low"#, w: #"Handle missing keys explicitly if they are expected."#, c: nil),
        ],
        a: [],
        u: #"https://docs.python.org/3/library/exceptions.html#KeyError"#)
    ErrorPattern(id: #"py-type"#, n: #"TypeError (Python)"#, lang: #"Python"#, app: nil,
        re: clRegex(#"TypeError: (.+)"#), need: nil, dep: nil,
        s: #"An operation got a value of the wrong type: $1"#,
        y: #"A variable holds a different type than expected, often None or a string where a number was needed."#,
        f: [
            Fix(t: #"Inspect the types on the failing line"#, d: #"Easy"#, r: #"Low"#, w: #"Print type() of each operand at the line shown in the last frame."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-type"#, n: #"TypeError: property of undefined/null"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"Cannot read propert(?:y|ies) of (undefined|null)"#), need: nil, dep: nil,
        s: #"Code read a property of a value that was $1."#,
        y: #"A variable, function result or API response was empty when it was used."#,
        f: [
            Fix(t: #"Find the value that is $1"#, d: #"Easy"#, r: #"Low"#, w: #"Check the file and line in the first frame and trace where the value comes from."#, c: nil),
            Fix(t: #"Guard the access"#, d: #"Easy"#, r: #"Low"#, w: #"Use optional chaining (a?.b) or validate data before use."#, c: nil),
        ],
        a: [],
        u: #"https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/TypeError"#)
    ErrorPattern(id: #"js-ref"#, n: #"ReferenceError"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"ReferenceError: (\S+) is not defined"#), need: nil, dep: nil,
        s: #"The name '$1' was used but never declared."#,
        y: #"A missing import or declaration, a typo, or a variable used outside its scope."#,
        f: [
            Fix(t: #"Check imports and spelling"#, d: #"Easy"#, r: #"Low"#, w: #"Make sure $1 is declared or imported in the failing file."#, c: nil),
        ],
        a: [],
        u: #"https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/ReferenceError"#)
    ErrorPattern(id: #"node-mod"#, n: #"Module could not be resolved"#, lang: #"JavaScript"#, app: #"Node.js"#,
        re: clRegex(#"Cannot find module '([^']+)'|ERR_MODULE_NOT_FOUND"#), need: nil, dep: 1,
        s: #"Node.js couldn't resolve the module '$1'."#,
        y: #"The package isn't installed, or a relative path or file extension is wrong (ES modules need explicit extensions)."#,
        f: [
            Fix(t: #"Install dependencies"#, d: #"Easy"#, r: #"Low"#, w: #"Run this in the project folder."#, c: #"npm install"#),
            Fix(t: #"Check the import path"#, d: #"Easy"#, r: #"Low"#, w: #"Verify the file exists and its extension and casing match."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"git-nff"#, n: #"Push rejected (non-fast-forward)"#, lang: #"Git"#, app: nil,
        re: clRegex(#"non-fast-forward|\[rejected\]|failed to push some refs"#), need: nil, dep: nil,
        s: #"The remote has commits your local branch doesn't have, so Git refused the push."#,
        y: #"Someone pushed to the same branch, or history was rewritten locally."#,
        f: [
            Fix(t: #"Integrate remote changes first"#, d: #"Medium"#, r: #"Low"#, w: #"Rebase your work onto the remote branch, then push again."#, c: #"git pull --rebase"#),
        ],
        a: [#"Don't force-push until you have checked what you would overwrite."#],
        u: nil)
    ErrorPattern(id: #"git-auth"#, n: #"Git authentication failed"#, lang: #"Git"#, app: nil,
        re: clRegex(#"Authentication failed|Permission denied \(publickey\)|could not read Username"#), need: nil, dep: nil,
        s: #"Git couldn't authenticate with the remote."#,
        y: #"The token, password or SSH key is missing, expired or lacks access to the repository."#,
        f: [
            Fix(t: #"Test your SSH key"#, d: #"Easy"#, r: #"Low"#, w: #"Check that the key is accepted."#, c: #"ssh -T git@github.com"#),
            Fix(t: #"Use a personal access token over HTTPS"#, d: #"Easy"#, r: #"Low"#, w: #"Passwords are no longer accepted by most hosts."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"c-undef"#, n: #"Undefined reference (linker)"#, lang: #"C/C++"#, app: nil,
        re: clRegex(#"undefined reference to [`']?([^'\n]+)"#), need: nil, dep: 1,
        s: #"The linker found a call to $1 but no definition."#,
        y: #"The implementing source file or library isn't part of the link step, or link order is wrong."#,
        f: [
            Fix(t: #"Link the missing library or source"#, d: #"Medium"#, r: #"Low"#, w: #"Add the library with -l (placed after the objects that use it) or add the .c/.cpp file to the build."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"segv"#, n: #"Segmentation fault"#, lang: #"C/C++"#, app: nil,
        re: clRegex(#"Segmentation fault|SIGSEGV"#), need: nil, dep: nil,
        s: #"The program accessed memory it doesn't own."#,
        y: #"Typical causes are null or dangling pointers and out-of-bounds access."#,
        f: [
            Fix(t: #"Run with AddressSanitizer"#, d: #"Medium"#, r: #"Low"#, w: #"Rebuild with sanitizer support to get the exact faulting line."#, c: #"gcc -g -fsanitize=address main.c"#),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-iae"#, n: #"IllegalArgumentException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"IllegalArgumentException"#), need: nil, dep: nil,
        s: #"A method was called with an argument it doesn't accept."#,
        y: #"The value is out of range, null, or in the wrong format; the exception message usually says which."#,
        f: [
            Fix(t: #"Check the argument at the top frame"#, d: #"Easy"#, r: #"Low"#, w: #"Inspect the value passed at the first frame in your own code."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-ise"#, n: #"IllegalStateException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"IllegalStateException"#), need: nil, dep: nil,
        s: #"A method was called at a time when the object wasn't ready for it."#,
        y: #"Code ran in the wrong order, or something was used before initialization or after being closed."#,
        f: [
            Fix(t: #"Check the order of calls"#, d: #"Easy"#, r: #"Low"#, w: #"Find what should have happened before the failing call, such as init or open."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-uoe"#, n: #"UnsupportedOperationException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"UnsupportedOperationException"#), need: nil, dep: nil,
        s: #"An operation was attempted that this object doesn't support."#,
        y: #"Commonly modifying an immutable collection such as List.of() or Collections.unmodifiableList()."#,
        f: [
            Fix(t: #"Copy into a mutable collection"#, d: #"Easy"#, r: #"Low"#, w: #"Wrap it, for example new ArrayList<>(list), before modifying."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-aioobe"#, n: #"ArrayIndexOutOfBoundsException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"ArrayIndexOutOfBoundsException"#), need: nil, dep: nil,
        s: #"Code used an array index outside the array's bounds."#,
        y: #"An off-by-one error or an unchecked length."#,
        f: [
            Fix(t: #"Check index against length"#, d: #"Easy"#, r: #"Low"#, w: #"The message gives the index and the length; compare them at the failing line."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-cce"#, n: #"ClassCastException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"ClassCastException"#), need: nil, dep: nil,
        s: #"An object was cast to a type it isn't."#,
        y: #"A wrong cast, or the same class loaded by two class loaders (common with mods and plugins)."#,
        f: [
            Fix(t: #"Check the actual type"#, d: #"Easy"#, r: #"Low"#, w: #"The message names both classes; confirm what really reaches the cast."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-attr"#, n: #"AttributeError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"AttributeError: (.+)"#), need: nil, dep: nil,
        s: #"An attribute or method was used that the object doesn't have: $1"#,
        y: #"Often a None value where an object was expected, a typo, or a different library version."#,
        f: [
            Fix(t: #"Print the object and its type"#, d: #"Easy"#, r: #"Low"#, w: #"Check what the variable actually holds just before the failing line."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-import"#, n: #"ImportError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"ImportError: cannot import name '([^']+)'"#), need: nil, dep: nil,
        s: #"Python found the module but it has no name '$1'."#,
        y: #"A version mismatch, a typo, or a circular import."#,
        f: [
            Fix(t: #"Check the installed version"#, d: #"Easy"#, r: #"Low"#, w: #"Look at the library version and its docs for that name."#, c: #"python -m pip show <package>"#),
            Fix(t: #"Look for circular imports"#, d: #"Medium"#, r: #"Low"#, w: #"Two modules importing each other can leave a name undefined."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-fnf"#, n: #"FileNotFoundError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"FileNotFoundError: .*'([^']+)'"#), need: nil, dep: nil,
        s: #"Python couldn't find the file or folder '$1'."#,
        y: #"Relative paths depend on the working directory the program was started from."#,
        f: [
            Fix(t: #"Print the working directory"#, d: #"Easy"#, r: #"Low"#, w: #"Confirm where the program is running and use an absolute path to test."#, c: #"python -c "import os; print(os.getcwd())""#),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-index"#, n: #"IndexError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"IndexError: (.+)"#), need: nil, dep: nil,
        s: #"A sequence was indexed past its end: $1"#,
        y: #"The list is shorter than expected, often empty."#,
        f: [
            Fix(t: #"Check the length first"#, d: #"Easy"#, r: #"Low"#, w: #"Print len() before the failing line."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-value"#, n: #"ValueError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"ValueError: (.+)"#), need: nil, dep: nil,
        s: #"A function received the right type but an unacceptable value: $1"#,
        y: #"Input data doesn't have the expected format, such as converting text that isn't a number."#,
        f: [
            Fix(t: #"Inspect the raw value"#, d: #"Easy"#, r: #"Low"#, w: #"Print the value being converted or unpacked at the failing line."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"git-conflict"#, n: #"Merge conflict"#, lang: #"Git"#, app: nil,
        re: clRegex(#"CONFLICT \(|Automatic merge failed"#), need: nil, dep: nil,
        s: #"Git couldn't merge automatically because both sides changed the same lines."#,
        y: #"Two branches edited the same part of a file."#,
        f: [
            Fix(t: #"See the conflicted files"#, d: #"Easy"#, r: #"Low"#, w: #"Lists files marked as unmerged."#, c: #"git status"#),
            Fix(t: #"Edit and mark resolved"#, d: #"Medium"#, r: #"Low"#, w: #"Open each file, resolve the <<<<<<< ======= >>>>>>> sections, then stage and commit."#, c: nil),
        ],
        a: [#"Don't commit the conflict markers."#],
        u: nil)
    ErrorPattern(id: #"git-detached"#, n: #"Detached HEAD"#, lang: #"Git"#, app: nil,
        re: clRegex(#"detached HEAD"#), need: nil, dep: nil,
        s: #"Git is in 'detached HEAD' state: HEAD points at a commit instead of a branch."#,
        y: #"You checked out a commit, tag or remote branch directly. Commits made here belong to no branch."#,
        f: [
            Fix(t: #"Keep your work on a branch"#, d: #"Easy"#, r: #"Low"#, w: #"Create a branch at the current commit before switching away."#, c: #"git switch -c my-branch"#),
            Fix(t: #"Go back to a branch"#, d: #"Easy"#, r: #"Low"#, w: #"Return to an existing branch if you only wanted to look around."#, c: #"git switch -"#),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"node-esm"#, n: #"ESM / CommonJS conflict"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"ERR_REQUIRE_ESM|Cannot use import statement outside a module|require\(\) of ES Module"#), need: nil, dep: nil,
        s: #"CommonJS and ES module syntax were mixed in a way Node.js doesn't allow."#,
        y: #"A package is ESM-only but loaded with require(), or a file uses import without being treated as a module."#,
        f: [
            Fix(t: #"Mark the project as ESM"#, d: #"Easy"#, r: #"Low"#, w: #"Set "type": "module" in package.json, or rename the file to .mjs."#, c: nil),
            Fix(t: #"Use dynamic import()"#, d: #"Medium"#, r: #"Low"#, w: #"Load ESM-only packages with import() from CommonJS code."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"npm-eresolve"#, n: #"npm dependency conflict (ERESOLVE)"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"ERESOLVE|unable to resolve dependency tree"#), need: nil, dep: 1,
        s: #"npm couldn't build a dependency tree because two packages require incompatible versions."#,
        y: #"A package has a peer dependency your project doesn't satisfy."#,
        f: [
            Fix(t: #"Read the Found and peer lines"#, d: #"Easy"#, r: #"Low"#, w: #"They show which package wants which version."#, c: nil),
            Fix(t: #"Upgrade or align the packages"#, d: #"Medium"#, r: #"Low"#, w: #"Update the package that is out of date so the ranges overlap."#, c: nil),
            Fix(t: #"Ignore peer conflicts (last resort)"#, d: #"Easy"#, r: #"Medium"#, w: #"Installs despite the conflict; things may break at runtime."#, c: #"npm install --legacy-peer-deps"#),
        ],
        a: [#"Don't use --force until you've read the conflict."#],
        u: nil)
    ErrorPattern(id: #"node-eacces"#, n: #"Permission denied (EACCES)"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"\bEACCES\b"#), need: nil, dep: nil,
        s: #"Node or npm was denied access to a file or folder."#,
        y: #"The target is owned by another user, typically from a global install or an earlier sudo run."#,
        f: [
            Fix(t: #"Install locally or use a version manager"#, d: #"Medium"#, r: #"Low"#, w: #"Use a project-local install, or manage Node with nvm so global packages live in your home folder."#, c: nil),
            Fix(t: #"Fix ownership of the folder"#, d: #"Medium"#, r: #"Medium"#, w: #"Check which user owns the path shown in the error before changing it."#, c: nil),
        ],
        a: [#"Don't run npm with sudo."#],
        u: nil)
    ErrorPattern(id: #"ts-error"#, n: #"TypeScript compiler error"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"error TS(\d+)"#), need: nil, dep: nil,
        s: #"The TypeScript compiler reported error TS$1 and stopped type checking."#,
        y: #"The code doesn't satisfy the declared types, or a name, import or setting is missing."#,
        f: [
            Fix(t: #"Open the file and line shown"#, d: #"Easy"#, r: #"Low"#, w: #"The message gives file, line and column; read it as written."#, c: nil),
            Fix(t: #"Search the error code"#, d: #"Easy"#, r: #"Low"#, w: #"Search TS$1 together with the key words of the message."#, c: nil),
        ],
        a: [#"Don't silence it with any or @ts-ignore before understanding it."#],
        u: nil)
    ErrorPattern(id: #"js-json"#, n: #"Invalid JSON"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"Unexpected token[^\n]*in JSON|is not valid JSON|Unexpected end of JSON input"#), need: nil, dep: nil,
        s: #"JSON.parse received text that isn't valid JSON."#,
        y: #"Often an HTML error page or an empty response was returned instead of JSON."#,
        f: [
            Fix(t: #"Log the raw text before parsing"#, d: #"Easy"#, r: #"Low"#, w: #"Print the string and the response status to see what actually came back."#, c: nil),
            Fix(t: #"Check the request URL"#, d: #"Easy"#, r: #"Low"#, w: #"A wrong URL commonly returns an HTML page."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-stack"#, n: #"Maximum call stack exceeded"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"Maximum call stack size exceeded"#), need: nil, dep: nil,
        s: #"Functions called each other too deeply, usually through infinite recursion."#,
        y: #"A recursive function has no working base case, or two functions call each other endlessly."#,
        f: [
            Fix(t: #"Find the repeating frames"#, d: #"Easy"#, r: #"Low"#, w: #"The same functions repeat in the stack; one of them needs a stop condition."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-promise"#, n: #"Unhandled promise rejection"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"UnhandledPromiseRejection|Unhandled(?:Promise)? ?[Rr]ejection"#), need: nil, dep: nil,
        s: #"A promise failed and nothing handled the failure."#,
        y: #"An async function threw, or a promise rejected, without a catch or try/catch."#,
        f: [
            Fix(t: #"Add error handling"#, d: #"Easy"#, r: #"Low"#, w: #"Wrap the await in try/catch or add .catch() to the promise chain."#, c: nil),
            Fix(t: #"Find the original error"#, d: #"Easy"#, r: #"Low"#, w: #"Read the error the rejection carries; it names the real cause."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-syntax"#, n: #"SyntaxError"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"SyntaxError: (.+)"#), need: nil, dep: nil,
        s: #"The JavaScript engine couldn't parse the code: $1"#,
        y: #"A typo, a missing bracket or comma, or syntax the runtime doesn't support."#,
        f: [
            Fix(t: #"Check the line before the reported one"#, d: #"Easy"#, r: #"Low"#, w: #"Missing brackets or commas are often reported on the next line."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"c-header"#, n: #"Missing header file"#, lang: #"C/C++"#, app: nil,
        re: clRegex(#"fatal error: ([^\s:]+): No such file or directory"#), need: nil, dep: nil,
        s: #"The compiler couldn't find the header $1."#,
        y: #"The development package isn't installed, or its folder isn't on the include path."#,
        f: [
            Fix(t: #"Install the development package"#, d: #"Medium"#, r: #"Low"#, w: #"Headers usually come in a -dev or -devel package for the library."#, c: nil),
            Fix(t: #"Add the include path"#, d: #"Medium"#, r: #"Low"#, w: #"Pass the folder containing the header with -I."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"c-compile"#, n: #"C/C++ compile error"#, lang: #"C/C++"#, app: nil,
        re: clRegex(#"error: ('[^']+' undeclared|unknown type name '[^']+'|implicit declaration of function '[^']+')"#), need: nil, dep: nil,
        s: #"The compiler rejected the code: $1"#,
        y: #"A missing declaration or include, or a typo in a name."#,
        f: [
            Fix(t: #"Include or declare it"#, d: #"Easy"#, r: #"Low"#, w: #"Add the header that declares the name, or declare it before use."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-zero"#, n: #"ZeroDivisionError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"ZeroDivisionError"#), need: nil, dep: nil,
        s: #"A division or modulo used zero as the divisor."#,
        y: #"A value that should be non-zero was 0, often from empty input, an unset config value or a default."#,
        f: [
            Fix(t: #"Check the divisor before dividing"#, d: #"Easy"#, r: #"Low"#, w: #"Guard with if divisor != 0 and handle the zero case explicitly."#, c: nil),
            Fix(t: #"Check where the value comes from"#, d: #"Easy"#, r: #"Low"#, w: #"Print the value and its type just before the division."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-perm"#, n: #"PermissionError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"PermissionError"#), need: nil, dep: nil,
        s: #"Python was denied access to a file or folder."#,
        y: #"The path needs higher privileges, is read-only, is open in another program, or is protected by the operating system."#,
        f: [
            Fix(t: #"Check the path and its permissions"#, d: #"Easy"#, r: #"Low"#, w: #"Confirm the path exists and that your user can read or write it."#, c: nil),
            Fix(t: #"Use a writable folder"#, d: #"Easy"#, r: #"Low"#, w: #"Write to your home folder or a temp folder instead of a system folder."#, c: nil),
        ],
        a: [#"Don't run the whole script as administrator or root just to skip the error."#],
        u: nil)
    ErrorPattern(id: #"py-mem"#, n: #"MemoryError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"MemoryError"#), need: nil, dep: nil,
        s: #"Python could not allocate more memory."#,
        y: #"A data structure is much larger than expected, or the process reached the memory limit on this device."#,
        f: [
            Fix(t: #"Process data in chunks"#, d: #"Medium"#, r: #"Low"#, w: #"Stream files or use generators instead of building huge lists in memory."#, c: nil),
            Fix(t: #"Check what is being loaded"#, d: #"Easy"#, r: #"Low"#, w: #"Print the size of the input before loading it."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-recursion"#, n: #"RecursionError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"RecursionError|maximum recursion depth exceeded"#), need: nil, dep: nil,
        s: #"A function called itself too many times without stopping."#,
        y: #"The recursive function has no base case that is reached, or the input is nested deeper than Python allows."#,
        f: [
            Fix(t: #"Check the base case"#, d: #"Easy"#, r: #"Low"#, w: #"Make sure the function returns without calling itself for the smallest input."#, c: nil),
            Fix(t: #"Rewrite as a loop"#, d: #"Medium"#, r: #"Low"#, w: #"An iterative version avoids the recursion limit."#, c: nil),
        ],
        a: [#"Don't only raise the recursion limit without fixing the base case."#],
        u: nil)
    ErrorPattern(id: #"py-json"#, n: #"JSONDecodeError"#, lang: #"Python"#, app: nil,
        re: clRegex(#"json\.decoder\.JSONDecodeError|JSONDecodeError: Expecting"#), need: nil, dep: nil,
        s: #"Python's json module could not parse the text because it is not valid JSON."#,
        y: #"The file or response is empty, cut off, or contains HTML or plain text instead of JSON."#,
        f: [
            Fix(t: #"Print the raw text first"#, d: #"Easy"#, r: #"Low"#, w: #"Show the first 200 characters and the source of the data."#, c: nil),
            Fix(t: #"Check the URL or file path"#, d: #"Easy"#, r: #"Low"#, w: #"An error page or the wrong file often explains the bad input."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"py-conn"#, n: #"Connection error or timeout"#, lang: #"Python"#, app: nil,
        re: clRegex(#"ConnectionRefusedError|ConnectionResetError|ConnectionError|TimeoutError|Max retries exceeded"#), need: nil, dep: nil,
        s: #"A network connection failed or timed out."#,
        y: #"The server is not running or not reachable at that host and port, a firewall blocks it, or the request took too long."#,
        f: [
            Fix(t: #"Check the host and port"#, d: #"Easy"#, r: #"Low"#, w: #"Confirm the service is running and listening on the address your code uses."#, c: nil),
            Fix(t: #"Add a timeout and retry"#, d: #"Medium"#, r: #"Low"#, w: #"Set an explicit timeout and handle temporary failures."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-number"#, n: #"NumberFormatException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"NumberFormatException"#), need: nil, dep: nil,
        s: #"Java tried to convert text to a number, but the text is not a valid number."#,
        y: #"The input is empty, has spaces, uses a comma decimal separator, or is not numeric at all."#,
        f: [
            Fix(t: #"Print the value before parsing"#, d: #"Easy"#, r: #"Low"#, w: #"Show the exact text passed to Integer.parseInt or Double.parseDouble, and check for spaces or null."#, c: nil),
            Fix(t: #"Validate input first"#, d: #"Easy"#, r: #"Low"#, w: #"Trim the text and reject values that are not numbers."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-concurrent"#, n: #"ConcurrentModificationException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"ConcurrentModificationException"#), need: nil, dep: nil,
        s: #"A collection was changed while code was still looping over it."#,
        y: #"A for-each loop added or removed items from the same list or map, or another thread modified it."#,
        f: [
            Fix(t: #"Remove with the iterator"#, d: #"Easy"#, r: #"Low"#, w: #"Call iterator.remove() instead of list.remove() inside a for-each loop."#, c: nil),
            Fix(t: #"Copy the list before looping"#, d: #"Easy"#, r: #"Low"#, w: #"Iterate over a copy such as new ArrayList<>(list) when items are added or removed."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"java-time"#, n: #"DateTimeParseException"#, lang: #"Java"#, app: nil,
        re: clRegex(#"DateTimeParseException"#), need: nil, dep: nil,
        s: #"Java could not parse a date or time text with the pattern you gave it."#,
        y: #"The text and the pattern do not match: month names, seconds, time zone or the order of parts."#,
        f: [
            Fix(t: #"Compare text and pattern"#, d: #"Easy"#, r: #"Low"#, w: #"Check each part of the input against the DateTimeFormatter pattern, including the locale."#, c: nil),
            Fix(t: #"Use a standard formatter"#, d: #"Easy"#, r: #"Low"#, w: #"If the input is ISO-8601, use DateTimeFormatter.ISO_LOCAL_DATE_TIME without a custom pattern."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"node-enoent"#, n: #"File or folder not found"#, lang: #"JavaScript"#, app: #"Node.js"#,
        re: clRegex(#"ENOENT: no such file or directory|Error: ENOENT"#), need: nil, dep: nil,
        s: #"Node.js could not find the file or folder it was asked to open."#,
        y: #"The path is relative to a different working folder, has a typo, or the file was not created yet."#,
        f: [
            Fix(t: #"Print the resolved path"#, d: #"Easy"#, r: #"Low"#, w: #"Log path.resolve(yourPath) and the current folder with process.cwd()."#, c: nil),
            Fix(t: #"Check for the file before reading"#, d: #"Easy"#, r: #"Low"#, w: #"Use fs.existsSync(path), or create the folder with fs.mkdirSync(dir, { recursive: true })."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"node-eaddr"#, n: #"Port already in use"#, lang: #"JavaScript"#, app: #"Node.js"#,
        re: clRegex(#"EADDRINUSE"#), need: nil, dep: nil,
        s: #"Another program is already listening on the port your server tried to use."#,
        y: #"A previous run of your server is still running, or another app uses the same port."#,
        f: [
            Fix(t: #"Find and stop the old process"#, d: #"Easy"#, r: #"Low"#, w: #"Stop the earlier server process, then start it again."#, c: nil),
            Fix(t: #"Use another port"#, d: #"Easy"#, r: #"Low"#, w: #"Set a different PORT value, for example PORT=3001."#, c: #"PORT=3001 npm start"#),
        ],
        a: [#"Don't kill processes you don't recognise; check what is listening on the port first."#],
        u: nil)
    ErrorPattern(id: #"node-econn"#, n: #"Connection refused"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"ECONNREFUSED"#), need: nil, dep: nil,
        s: #"A connection to a server was refused."#,
        y: #"The server is not running, is listening on a different host or port, or a firewall blocked it."#,
        f: [
            Fix(t: #"Confirm the server is running"#, d: #"Easy"#, r: #"Low"#, w: #"Start the service and check its address and port."#, c: nil),
            Fix(t: #"Check host and port in your code"#, d: #"Easy"#, r: #"Low"#, w: #"localhost in a container, phone or emulator points at that device, not at your computer."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-cors"#, n: #"Request blocked by CORS"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"Access to (?:fetch|XMLHttpRequest) at .* blocked by CORS policy|CORS policy: No 'Access-Control-Allow-Origin'|has been blocked by CORS policy"#), need: nil, dep: nil,
        s: #"The browser blocked a cross-origin request because the server did not allow it."#,
        y: #"The API answered without an Access-Control-Allow-Origin header for your page's origin, or it does not allow the method or headers you sent."#,
        f: [
            Fix(t: #"Call the API from a server or proxy"#, d: #"Medium"#, r: #"Low"#, w: #"Forward the request through your own backend so the browser only talks to the same origin."#, c: nil),
            Fix(t: #"Allow the origin on the API"#, d: #"Easy"#, r: #"Low"#, w: #"For a local Ollama server, set OLLAMA_ORIGINS to allow your page."#, c: nil),
        ],
        a: [#"Don't disable browser web security to fix this."#],
        u: nil)
    ErrorPattern(id: #"js-fetch"#, n: #"Network request failed"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"TypeError: (?:Failed to fetch|NetworkError when attempting to fetch resource|Load failed)"#), need: nil, dep: nil,
        s: #"fetch() failed before a response arrived."#,
        y: #"There is no connection, the host does not exist, the server is down, a mixed-content or CORS rule blocked it, or a content blocker interfered."#,
        f: [
            Fix(t: #"Check the URL and connectivity"#, d: #"Easy"#, r: #"Low"#, w: #"Open the URL directly and verify that the device has a connection."#, c: nil),
            Fix(t: #"Look at the console for details"#, d: #"Easy"#, r: #"Low"#, w: #"CORS and mixed-content failures show a more specific message there."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"js-notfn"#, n: #"X is not a function"#, lang: #"JavaScript"#, app: nil,
        re: clRegex(#"(?:TypeError: )?\(?[\w$.]+\)? is not a function"#), need: nil, dep: nil,
        s: #"Code called a value as a function, but it is not one."#,
        y: #"The import is wrong (a default versus a named export), the object key is misspelled, or the value is still undefined at call time."#,
        f: [
            Fix(t: #"Log the value and its type"#, d: #"Easy"#, r: #"Low"#, w: #"Print console.log(typeof x, x) right before the call."#, c: nil),
            Fix(t: #"Check the import style"#, d: #"Easy"#, r: #"Low"#, w: #"CommonJS modules appear as an object under .default in ES module imports, and the opposite."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"git-notrepo"#, n: #"Not a git repository"#, lang: #"Git"#, app: nil,
        re: clRegex(#"not a git repository"#, [.caseInsensitive]), need: nil, dep: nil,
        s: #"Git ran in a folder that is not inside a Git repository."#,
        y: #"The command was run in the wrong folder, or the folder was not initialised as a repository."#,
        f: [
            Fix(t: #"Go to the project folder"#, d: #"Easy"#, r: #"Low"#, w: #"Use cd to enter the folder that contains the .git folder."#, c: #"git rev-parse --show-toplevel"#),
            Fix(t: #"Initialise the repository"#, d: #"Easy"#, r: #"Low"#, w: #"Run git init in an existing folder."#, c: #"git init"#),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"git-upstream"#, n: #"Branch has no upstream"#, lang: #"Git"#, app: nil,
        re: clRegex(#"has no upstream branch|set-upstream-to"#), need: nil, dep: nil,
        s: #"The branch you pushed has no remote branch linked to it."#,
        y: #"The branch is new and was never pushed, or the upstream link was removed."#,
        f: [
            Fix(t: #"Push and set the upstream"#, d: #"Easy"#, r: #"Low"#, w: #"Push the branch and link it to the remote."#, c: #"git push -u origin HEAD"#),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"ios-exception"#, n: #"Uncaught iOS exception"#, lang: #"Swift"#, app: nil,
        re: clRegex(#"Terminating app due to uncaught exception '([\w.]+)'|NSInvalidArgumentException|NSRangeException|NSInternalInconsistencyException|NSGenericException"#), need: nil, dep: nil,
        s: #"The app stopped because an exception was raised and nothing caught it: $1."#,
        y: #"Common causes are a missing Info.plist key, passing nil where a value is required, a bad index into a collection, or updating the UI off the main thread."#,
        f: [
            Fix(t: #"Find the first frame in your own code"#, d: #"Easy"#, r: #"Low"#, w: #"Read the stack trace from the top and find the first frame from your app, not a system framework."#, c: nil),
            Fix(t: #"Read the reason text"#, d: #"Easy"#, r: #"Low"#, w: #"The line after the exception name names the argument, key or selector that failed."#, c: nil),
            Fix(t: #"Check main-thread usage"#, d: #"Medium"#, r: #"Low"#, w: #"UI updates must run on the main thread, for example with @MainActor or DispatchQueue.main.async."#, c: nil),
        ],
        a: [],
        u: nil)
    ErrorPattern(id: #"ios-swift-fatal"#, n: #"Swift fatal error"#, lang: #"Swift"#, app: nil,
        re: clRegex(#"Fatal error: (Index out of range|Unexpectedly found nil[^\n]*|Erroneously|Can't unsafeBitCast|not enough bits)|Thread \d+: Fatal error"#), need: nil, dep: nil,
        s: #"Swift stopped the app with a fatal error: $1."#,
        y: #"A force-unwrapped value was nil, an array index was out of range, or fatalError() was called. Bad data or an empty response often triggers it."#,
        f: [
            Fix(t: #"Find the crash line"#, d: #"Easy"#, r: #"Low"#, w: #"The message shows the file and line. Inspect the value used there."#, c: nil),
            Fix(t: #"Use safe unwrapping"#, d: #"Easy"#, r: #"Low"#, w: #"Replace force unwrap ! and array[i] with if let, guard let and safe index checks."#, c: nil),
            Fix(t: #"Avoid fatalError in app code"#, d: #"Easy"#, r: #"Low"#, w: #"Use throwing errors or assertions instead, so bad input does not crash the app."#, c: nil),
        ],
        a: [#"Don't hide the failure with try! that still crashes on bad input."#],
        u: nil)
    ErrorPattern(id: #"ios-badaccess"#, n: #"EXC_BAD_ACCESS (memory crash)"#, lang: #"Swift"#, app: nil,
        re: clRegex(#"EXC_BAD_ACCESS|EXC_BAD_INSTRUCTION|EXC_CRASH \(SIGABRT\)|EXC_BREAKPOINT"#), need: nil, dep: nil,
        s: #"The app used memory it no longer owns or hit a trap instruction."#,
        y: #"A pointer to freed memory, a strong reference cycle, a force unwrap of nil (EXC_BREAKPOINT) or a stack overflow."#,
        f: [
            Fix(t: #"Turn on Address Sanitizer"#, d: #"Medium"#, r: #"Low"#, w: #"In Xcode, edit the scheme, open Diagnostics and turn on Address Sanitizer to find the bad access."#, c: nil),
            Fix(t: #"Check force unwraps and closures"#, d: #"Medium"#, r: #"Low"#, w: #"Look for captured objects that were freed, or closures that strongly capture self."#, c: nil),
            Fix(t: #"Read the crash report"#, d: #"Easy"#, r: #"Low"#, w: #"Check the crashed thread and the fatal error message in the console before the abort."#, c: nil),
        ],
        a: [],
        u: nil)
]

func genericExplanation(_ e: ExcLine?) -> Explanation {
    let name: String = e.map { $0.name.split(separator: ".").last.map(String.init) ?? $0.name } ?? "Error"
    let summary: String
    if let e = e {
        summary = "The program raised \(e.name)\(e.msg.isEmpty ? "" : ": " + e.msg)."
    } else {
        summary = "An error was reported."
    }
    return Explanation(
        id: "generic", n: name, s: summary,
        y: "CrashLens has no specific rule for this error, so only the exception type and stack trace were used.",
        f: [
            Fix(t: "Open the first frame in your own code", d: "Easy", r: "Low", w: "Skip library frames and inspect that line and its inputs.", c: nil),
            Fix(t: "Search the exact message", d: "Easy", r: "Low", w: "Search the message text without paths, ids or timestamps.", c: nil),
        ],
        a: [], u: nil)
}
