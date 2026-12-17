# Tutorial: how a computer runs a program

A hands-on introduction to what a CPU does, using CacaVM as the computer and
Caca Studio as the window into it. It starts from nothing more than having
played with the Little Man Computer (LMC), and ends with a C-like language and
a call into C#.

You do not need to know what a register, a stack or an instruction pointer is.
That is what this page is for.

| Part | What you learn |
|---|---|
| [1. Setting up](#1-setting-up) | Opening Caca Studio and its debugger |
| [2. From LMC to CacaVM](#2-from-lmc-to-cacavm) | What carries over, and what is new |
| [3. Memory](#3-memory) | Numbered boxes, bytes, and hexadecimal |
| [4. Registers](#4-registers) | The CPU's own handful of boxes |
| [5. The fetch-execute cycle](#5-the-fetch-execute-cycle) | The instruction pointer, and how a program moves |
| [6. Your first program](#6-your-first-program) | Adding two numbers, one step at a time |
| [7. Decisions and loops](#7-decisions-and-loops) | Tests, the flag, and jumps |
| [8. Using memory](#8-using-memory) | Storing and loading, labels, and text |
| [9. The stack](#9-the-stack) | The stack pointer, push and pop |
| [10. Subroutines](#10-subroutines) | Call and return |
| [11. Up a level: cacalang](#11-up-a-level-cacalang) | A language that writes the instructions for you |
| [12. Up again: .NET and C#](#12-up-again-net-and-c) | Calling C# from cacalang |
| [13. Exercises](#13-exercises) | Things to try |
| [14. Glossary](#14-glossary) | Every term on this page, in one line each |

---

## 1. Setting up

Get Caca Studio running:

- **macOS:** download the app from the
  [Releases](https://github.com/squidutils/cacasoft/releases) page and follow
  the install steps in [CacaSwift](CacaSwift).
- **Windows:** build and run `CacaVM/source/Caca.VM.Studio` (see [CacaVM](CacaVM)).

The main window is an editor on top and an output pane underneath. Three
toolbar actions matter for this tutorial:

| Action | What it does |
|---|---|
| **Compile & Run** | Turns your text into a program and runs it to the end |
| **Debug** | Opens the debugger, paused before the first instruction |
| **Examples** | Loads a ready-made program into the editor |

The **debugger** is where the learning happens. It shows the inside of the
machine and lets you run one instruction at a time:

| Pane | What it shows |
|---|---|
| **Registers** (left) | The CPU's registers and their current values |
| **Stack** (left, below) | What is currently on the stack |
| **Memory / instructions** (middle) | Your program as it sits in memory, with the next instruction highlighted |
| **VM output** (bottom) | Whatever the program has printed |
| **Step / Run / Reset** | Run one instruction, run freely, or start again |

Every program on this page can be pasted into the editor and stepped through.
Do that. Reading about a register changing is not the same as watching it.

---

## 2. From LMC to CacaVM

The Little Man Computer is a deliberately tiny model: 100 mailboxes, one
calculator (the accumulator), and a little man who fetches one instruction at
a time. CacaVM is the same idea grown up a little. Almost everything you know
carries over.

| Little Man Computer | CacaVM | What changed |
|---|---|---|
| 100 mailboxes, numbered 00 to 99 | About a million memory locations | Much more room; each location holds one byte |
| Each mailbox holds a 3-digit number | Each location holds 0 to 255 | Bigger values are spread over several locations |
| One accumulator | Several registers (`X`, `Y`, `A`, `B`, `C`) | More than one working value at a time |
| Program counter | Instruction pointer (`IP`) | Same job: "where am I in the program?" |
| `LDA` / `STA` (load, store) | `MOV`, `MOE`, `MOM` | Copy between registers and memory |
| `ADD` / `SUB` | `ADD`, `SUB`, `MUL`, `DIV`, and more | More arithmetic |
| `BRA` (branch always) | `JMP` | Same thing |
| `BRZ` / `BRP` (branch if zero / positive) | A test (`TEQ`, `TLT`, ...) then `JMT` / `JMF` | Testing and jumping are two separate steps |
| `INP` / `OUT` | `KEI 0x01` | Input and output go through one built-in routine |
| `HLT` | `KEI 0x02` | Stop |
| `DAT` | `DB` | Put data in memory alongside the program |
| *(nothing)* | The stack: `PSH`, `POP`, and the stack pointer `SP` | New |
| *(nothing)* | Subroutines: `CLL`, `RET` | New |

The language you type these instructions in is called **CIL** (the Caca
Intermediate Language). It is an *assembly language*: one line of text is one
instruction for the CPU.

---

## 3. Memory

Memory is a long row of numbered boxes. The number of a box is its
**address**. Each box holds one **byte**: a whole number from 0 to 255.

That is all memory is. It has no idea whether a byte is part of a number, a
letter, or an instruction. The meaning comes from how the program uses it.

### A minute on hexadecimal

Addresses and bytes are usually written in **hexadecimal** (base 16), marked
with `0x`. Hex uses the digits 0 to 9 and then A to F for ten to fifteen.

| Decimal | Hex | | Decimal | Hex |
|---|---|---|---|---|
| 0 | `0x00` | | 16 | `0x10` |
| 9 | `0x09` | | 65 | `0x41` |
| 10 | `0x0A` | | 255 | `0xFF` |
| 15 | `0x0F` | | 256 | `0x100` |

Hex is used because two hex digits are exactly one byte: `0x00` to `0xFF` is 0
to 255. You can type numbers either way in CIL. `MOV X, 10` and `MOV X, 0x0A`
are the same instruction.

### What is in memory when a program runs

When you run a program in Caca Studio, memory looks like this:

```mermaid
flowchart TD
    P["<b>Low addresses, from 0x00000</b><br/>Your program: instructions, and any data you declared"]
    F["Free memory<br/>(yours to use)"]
    S["<b>High addresses, up to 0xFFFFF</b><br/>The stack, which starts at the very top<br/>and grows downward"]
    P --- F --- S
```

Your program sits at the bottom, starting at address 0. The stack (part 9)
starts at the top and grows down toward it. The machine stops with an error if
the stack would ever run into your program.

Two things about values bigger than one byte:

- A number too big for one byte is stored across several neighbouring bytes.
- CacaVM stores the *smallest* part first. This is called **little-endian**.
  You will only notice it if you look at raw memory.

---

## 4. Registers

Going to memory is like walking to a filing cabinet. A **register** is a box
on the CPU's own desk: there are only a few, each has a name instead of an
address, and almost every instruction works on them.

LMC has one, the accumulator. CacaVM has these:

| Register | Size | Holds | Use it for |
|---|---|---|---|
| `X`, `Y` | 32 bits | about -2 billion to +2 billion | General work, counters, addresses |
| `A`, `B`, `C` | 16 bits | 0 to 65,535 | General work with smaller numbers |
| `AL`, `AH`, `BL`, `BH`, `CL`, `CH` | 8 bits | 0 to 255 | Single bytes, such as one character |
| `IP` | 32 bits | an address | The **instruction pointer**: where the CPU is in the program |
| `PC` | 32 bits | an address | The program counter (see part 5) |
| `SP` | 32 bits | an address | The **stack pointer**: where the top of the stack is |
| `SS` | 32 bits | an address | The stack segment: where the stack begins |

The last four are not for your data. The CPU uses them to keep track of
itself, and the debugger shows them so that you can watch it do so.

### The halves of A, B and C

`A` is not a separate box from `AL` and `AH`. It *is* those two, side by side:
`AL` is the low (right-hand) byte and `AH` is the high (left-hand) byte. `B`
and `C` work the same way.

```mermaid
flowchart LR
    subgraph A["Register A (16 bits)"]
        direction LR
        AH["AH<br/>high byte"] ~~~ AL["AL<br/>low byte"]
    end
```

So if you put `0x1234` in `A`, then `AH` is `0x12` and `AL` is `0x34`. Change
`AL` and you have changed `A`.

### Size matters

A register cannot hold more than its size allows. An 8-bit register holding
255 that has 1 added wraps round to 0, like a car's mileage counter rolling
over. When a result looks wrong, check that the register was big enough.

---

## 5. The fetch-execute cycle

A CPU does one thing, over and over, until told to stop:

```mermaid
flowchart LR
    F["<b>Fetch</b><br/>Read the instruction<br/>at the address in IP"] --> D["<b>Decode</b><br/>Work out which instruction<br/>it is and what it acts on"]
    D --> E["<b>Execute</b><br/>Do it: change a register,<br/>memory, or the output"]
    E --> N["<b>Advance</b><br/>Move IP on to the<br/>next instruction"]
    N --> F
```

This is LMC's little man walking to a mailbox, reading the slip, doing what it
says, and stepping to the next mailbox.

The register that makes it work is the **instruction pointer, `IP`**. It holds
the address of the instruction about to run. Each press of **Step** in the
debugger is one trip round this loop.

In CacaVM every instruction takes up exactly **6 bytes** of memory. So as a
program runs straight down, `IP` goes `0x00`, `0x06`, `0x0C`, `0x12`, `0x18`:
up by 6 each time.

> **`IP` and `PC`.** You will see both in the debugger. `IP` is the one to
> watch: it is the address of the highlighted instruction. In CacaVM `PC`
> simply sits one ahead of `IP` while the machine is paused. On many real CPUs
> there is only one such register, and people use the two names for the same
> thing.

A **jump** is nothing more than an instruction that puts a different address
into the instruction pointer. That is the whole secret of loops and decisions:
change where the CPU reads its next instruction from.

---

## 6. Your first program

Paste this into the editor. A `;` starts a comment, which the machine ignores.

```
; add.cil - add two numbers and print the result
        MOV     X, 7            ; put 7 in register X
        ADD     X, 5            ; X = X + 5
        MOV     AL, 0x06        ; ask for "print X as a number"
        KEI     0x01            ; call the built-in input/output routine
        KEI     0x02            ; halt
```

**Compile & Run** prints `12`.

Now press **Debug** and use **Step**. Before each step, predict what will
change, then check.

| Step | Instruction that runs | `IP` afterwards | What changed |
|---|---|---|---|
| *(start)* | | `0x00` | Nothing yet. `X` is 0 |
| 1 | `MOV X, 7` | `0x06` | `X` is `0x00000007` |
| 2 | `ADD X, 5` | `0x0C` | `X` is `0x0000000C`, which is 12 |
| 3 | `MOV AL, 0x06` | `0x12` | `AL` is `0x06` |
| 4 | `KEI 0x01` | `0x18` | `12` appears in the output |
| 5 | `KEI 0x02` | | The program halts |

What each instruction means:

- **`MOV destination, source`** copies a value into a register. Read it as
  "destination *becomes* source". LMC's `LDA` is the nearest relative.
- **`ADD X, 5`** adds 5 to `X` and leaves the answer in `X`. `SUB`, `MUL` and
  `DIV` work the same way.
- **`KEI`** asks the machine itself to do something your program cannot do
  alone, such as printing. `KEI 0x01` is input and output, and the value in
  `AL` chooses which kind. This is LMC's `INP` and `OUT`.
- **`KEI 0x02`** halts. Always end with it.

The input and output choices you will use on this page:

| `AL` | `KEI 0x01` does this |
|---|---|
| `0x01` | Prints the single character in `AH` |
| `0x02` | Prints text from memory: `X` is its address, `B` its length |
| `0x06` | Prints the number in `X` |

The full list is in [CIL-Standard-Library](CIL-Standard-Library).

---

## 7. Decisions and loops

LMC decides with `BRZ` ("branch if the accumulator is zero"). CacaVM splits
that into two steps:

1. A **test** compares two registers and records the answer, true or false, in
   a hidden one-bit note called the **flag**.
2. A **conditional jump** looks at the flag and either jumps or carries on.

| Test | True when |
|---|---|
| `TEQ a, b` | `a` equals `b` |
| `TNE a, b` | `a` does not equal `b` |
| `TLT a, b` | `a` is less than `b` |
| `TMT a, b` | `a` is more than `b` |

| Jump | Jumps when |
|---|---|
| `JMP place` | Always |
| `JMT place` | The flag is true |
| `JMF place` | The flag is false |

A `place` is a **label**: a name followed by a colon, written on a line of its
own. It marks a spot in the program so that you do not have to work out
addresses yourself. The assembler replaces each label with a real address.

This program counts down from 3:

```
; countdown.cil - print 3, 2, 1
        MOV     X, 3            ; the counter
        MOV     Y, 0            ; the value to compare against
loop:
        TEQ     X, Y            ; is X equal to 0? (sets the flag)
        JMT     done            ; if the flag is true, leave the loop
        MOV     AL, 0x06
        KEI     0x01            ; print X
        MOV     AL, 0x01
        MOV     AH, 0x0A
        KEI     0x01            ; print a newline
        DEC     X               ; X = X - 1
        JMP     loop            ; go round again
done:
        KEI     0x02            ; halt
```

It prints `3`, `2`, `1` on separate lines. (`0x0A` is the code for "new line",
and `DEC` subtracts one. `INC` adds one.)

```mermaid
flowchart TD
    S["X = 3, Y = 0"] --> T{"TEQ X, Y<br/>is X equal to 0?"}
    T -- "true: JMT done" --> H["KEI 0x02<br/>halt"]
    T -- "false: carry on" --> P["print X and a newline"]
    P --> D["DEC X"]
    D -- "JMP loop" --> T
```

Step through it and watch `IP`. Most of the time it climbs by 6. At
`JMP loop` it drops back to the address of `loop`. That backward jump *is* the
loop. Nothing else in the machine knows a loop exists.

---

## 8. Using memory

Registers are few. When a program needs to keep more than a handful of values,
or any text, it uses memory.

| Instruction | Meaning | LMC relative |
|---|---|---|
| `MOM register, address` | **Store**: copy the register's byte into memory | `STA` |
| `MOE register, address` | **Load**: copy a byte from memory into the register | `LDA` |

Both move one byte at a time.

```
; memory.cil - store a byte in memory and read it back
        MOV     BL, 'Z'
        MOM     BL, 0x0300      ; memory[0x0300] = BL
        MOV     BL, 0           ; wipe the register
        MOE     AH, 0x0300      ; AH = memory[0x0300]
        MOV     AL, 0x01
        KEI     0x01            ; print AH
        KEI     0x02            ; halt
```

It prints `Z`. The register was wiped, so the `Z` can only have come back from
memory. (`'Z'` in quotes means "the number that stands for the letter Z". Text
in a computer is numbers: `'A'` is 65, `'Z'` is 90.)

The address can also come from a register. `MOE AH, X` loads from whatever
address `X` currently holds. A register used like this, holding an address
rather than a value, is called a **pointer**. Add 1 to `X` and it points at the
next byte, which is how a program walks along a piece of text or a list.

### Data in the program: DB

`DB` ("define bytes") places data directly in memory as part of your program,
like LMC's `DAT`. Load **Examples > CIL > Hello World**:

```
        JMP     main            ; skip over data section

hello:
        DB      "Hello, World", 0x0A, 0x00   ; 14 bytes: text + newline + null

main:
        MOV     AL, 0x02        ; KEI 0x01 mode: write string from memory
        MOV     X, hello        ; X = address of string data
        MOV     BL, 13          ; BL = length of string (13 bytes)
        KEI     0x01            ; write string to stdout
        KEI     0x02            ; halt
```

Two things to notice:

- **`MOV X, hello`** puts the *address* of the text into `X`. The label
  `hello` stands for the place where the bytes are, not the bytes themselves.
- **`JMP main`** is the first instruction for a reason. The CPU cannot tell
  data from instructions. Without the jump it would run straight into the
  letters of "Hello, World" and try to execute them. Programs therefore jump
  over their own data.

---

## 9. The stack

The stack is a region of memory used as a pile. You can do two things with it:

- **Push** a value onto the top of the pile (`PSH`).
- **Pop** the top value back off (`POP`).

The last thing pushed is the first thing popped, like a pile of plates. This
is called **last in, first out**.

The CPU keeps track of the top of the pile with the **stack pointer, `SP`**.
In CacaVM the stack starts at the very top of memory and grows *downward*:

- `PSH` first moves `SP` down by one, then writes the byte there.
- `POP` reads the byte at `SP`, then moves `SP` back up by one.

```
; stack.cil - last in, first out
        MOV     BL, 'A'
        PSH     BL              ; push 'A'
        MOV     BL, 'B'
        PSH     BL              ; push 'B' on top of it
        MOV     AL, 0x01        ; "print the character in AH"
        POP     AH              ; AH = 'B' (the last one pushed)
        KEI     0x01
        POP     AH              ; AH = 'A'
        KEI     0x01
        KEI     0x02            ; halt
```

It prints `BA`: pushed in the order A, B, popped in the order B, A.

Step through it and watch `SP` in the debugger:

| After | `SP` | On the stack (top first) |
|---|---|---|
| *(start)* | `0xFFFFF` | *(empty)* |
| `PSH BL` (A) | `0xFFFFE` | `A` |
| `PSH BL` (B) | `0xFFFFD` | `B`, `A` |
| `POP AH` | `0xFFFFE` | `A` |
| `POP AH` | `0xFFFFF` | *(empty)* |

```mermaid
flowchart LR
    subgraph T0["Start"]
        direction TB
        a0["0xFFFFE: (unused)"]
        a1["0xFFFFD: (unused)"]
    end
    subgraph T1["After PSH 'A'"]
        direction TB
        b0["0xFFFFE: 'A' ← SP"]
        b1["0xFFFFD: (unused)"]
    end
    subgraph T2["After PSH 'B'"]
        direction TB
        c0["0xFFFFE: 'A'"]
        c1["0xFFFFD: 'B' ← SP"]
    end
    T0 --> T1 --> T2
```

Things worth knowing:

- **One byte per push.** `PSH` and `POP` each move a single byte. Pushing a
  32-bit register such as `X` pushes only its lowest byte. Programs that need
  to save a whole 32-bit value push it as four bytes.
- **You do not set `SP` yourself.** It is read-only. Only `PSH`, `POP` and
  their relatives move it.
- **`SS`, the stack segment,** marks where the stack begins. It starts equal
  to `SP`, and you can leave it alone.
- **Always pop what you push.** A program that pushes more than it pops will
  eventually run the stack down into itself, and the machine will stop it.

What is the stack for? Somewhere to put things temporarily without having to
choose an address: saving a register you are about to overwrite, handing
values to a subroutine, and (in part 11) holding a function's variables.

---

## 10. Subroutines

A **subroutine** is a piece of program you can run from several places, coming
back each time to where you left. LMC has nothing like it.

| Instruction | Meaning |
|---|---|
| `CLL place` | **Call**: remember where I am, then jump to `place` |
| `RET` | **Return**: go back to the place remembered by the most recent call |

```
; call.cil - a subroutine called twice
        JMP     main            ; skip over the subroutine

star:
        MOV     AL, 0x01
        MOV     AH, '*'
        KEI     0x01            ; print '*'
        RET                     ; go back to wherever we were called from

main:
        CLL     star            ; call it once
        CLL     star            ; and again
        KEI     0x02            ; halt
```

It prints `**`. The four lines of `star` exist once but run twice, and each
time `RET` returns to a *different* place: the instruction after whichever
`CLL` was used.

```mermaid
sequenceDiagram
    participant M as main
    participant S as star
    participant C as Call stack
    M->>C: CLL star (remember the address after the first CLL)
    M->>S: jump to star
    S-->>M: RET (back to just after the first CLL)
    M->>C: CLL star (remember the address after the second CLL)
    M->>S: jump to star
    S-->>M: RET (back to just after the second CLL)
```

How does `RET` know where to go? `CLL` saves the **return address** (the
address of the instruction after itself) on a pile, and `RET` takes the top
one off. Because it is a pile, a subroutine can call another subroutine, which
can call another, and each `RET` goes back to the right place.

> **CacaVM keeps return addresses on their own call stack**, separate from the
> `PSH`/`POP` stack of part 9, and up to 255 calls deep. Many real CPUs use a
> single stack for both, which is why "the stack" and "the call stack" are
> often spoken of as one thing.

A subroutine usually needs values to work on. The simple way is to agree on
registers ("put the number in `X` before you call"). The general way is to
push the values and let the subroutine pop them.
`CacaVM/examples/factorial_recursive.cil` does this, and is a subroutine that
calls *itself*. It is a good one to step through once this page makes sense.

---

## 11. Up a level: cacalang

Writing every `MOV` yourself gets old quickly. A **high-level language** lets
you say what you mean, and a program called a **compiler** writes the
instructions for you.

This project's high-level language is **cacalang**. Here is part 6's program
again:

```
var x = 7;
x = x + 5;
print x;
```

And part 7's countdown:

```
var n = 3;
while n > 0 do
    print n;
    n = n - 1;
end;
```

No registers, no addresses, no labels, no `KEI`. But the machine has not
changed. It still only understands CIL instructions, so the cacalang compiler
turns your program into CIL first:

```mermaid
flowchart LR
    C["cacalang source<br/>(.caca)"] -- "compiler" --> I["CIL assembly<br/>(.cil)"]
    I -- "assembler" --> B["bytes in memory"]
    B -- "CacaVM runs them" --> O["output"]
```

### See it happen

In Caca Studio, load **Examples > cacalang > FizzBuzz** and press **Debug**.
The debugger now has an extra pane on the right with your cacalang source,
next to the CIL the compiler produced from it. Step, and you are watching both
levels at once.

What you will notice is how much CIL a little cacalang becomes. The three-line
program above compiles to about 190 lines of CIL. Most of that is a routine
for printing a number, but even `var x = 7` on its own becomes this:

```
PSHN 0x4        ; reserve 4 bytes on the stack for x
MOV Y, 7        ; the value 7
MOV X, SP       ; X = address of the top of the stack, where x lives
MOM Y, X        ; store the lowest byte of 7 there
SHR Y, 8        ; shift Y right to get at its next byte
MOV X, SP
ADD X, 1        ; the next address along
MOM Y, X        ; store the next byte
                ; ...and twice more, for 4 bytes in all
```

(The comments are added here; the compiler does not write them.)

Everything in it is something you have already met:

- **Variables live on the stack.** `var x` is four bytes of stack, reserved by
  `PSHN` (a `PSH` that reserves several bytes at once). There is no "variable"
  inside the machine, only an agreed place in memory.
- **`SP` tells the program where they are.** The compiler finds `x` by its
  distance from the stack pointer.
- **An `int` is 32 bits but memory moves one byte at a time,** so storing one
  takes four `MOM`s. This is the "bigger values are spread over several
  locations" from part 3.
- **A `while` loop is a test and a jump,** exactly as in part 7.
- **A function is a subroutine.** `func square` becomes the label
  `func_square`, calling it becomes `CLL func_square`, and `return` becomes
  `RET`.

```
func square(n: int): int do
    return n * n;
end

print square(6);
```

This prints `36`. The argument `6` is pushed onto the stack, as four bytes,
just before the `CLL`. That is the "general way" of passing values from
part 10.

That is what a high-level language is: a more comfortable way of writing down
the same registers, memory, stack and jumps.

### What cacalang can and cannot do on CacaVM

CacaVM is a small machine, so a cacalang program that is going to run on it
has to stay within what the machine has:

| On CacaVM | |
|---|---|
| `int`, `bool`, arithmetic, `if`, `for`, `while`, functions, `print`, `read_int` | Supported |
| `float` | Not supported: the machine has no instructions for fractions |
| `string` | Only as text written directly after `print` |
| `extern func` (part 12) | Not supported: there is no .NET inside CacaVM |

The whole language is described in [Cacalang-Language](Cacalang-Language).

---

## 12. Up again: .NET and C#

CacaVM is one place a cacalang program can run. The compiler can also aim at
other machines:

```mermaid
flowchart LR
    S["cacalang source"] --> C{"cacalang<br/>compiler"}
    C -- "CIL" --> V["CacaVM<br/>(this tutorial)"]
    C -- ".NET IL" --> N[".NET runtime<br/>(can call C#)"]
    C -- "C" --> X["A native program,<br/>or a bootable kernel"]
```

The same source, three very different computers underneath. Each one still
does what parts 3 to 10 describe: it has registers, memory, a stack and an
instruction pointer. They are simply faster, larger, and (apart from CacaVM)
not built for you to watch.

When the target is **.NET**, a cacalang program can call code written in C#.
This is called **interop**. You declare the outside function with
`extern func`, saying where it lives:

```
extern func sqrt(x: float): float from "System.Math.Sqrt";

print sqrt(2.0);
```

`System.Math.Sqrt` is part of .NET's own library. You can call your own C# the
same way. This is `cacalang/samples/interop/Hello.cs`:

```csharp
namespace Interop;

public static class Hello
{
    public static void SayHello() => Console.WriteLine("Hello, World from C#!");

    public static string Reverse(string text)
    {
        var characters = text.ToCharArray();
        Array.Reverse(characters);
        return new string(characters);
    }
}
```

And this is the cacalang that uses it, `cacalang/samples/interop/hello.caca`:

```
extern func say_hello() from "Interop.Hello.SayHello";
extern func reverse(text: string): string from "Interop.Hello.Reverse";

say_hello();
print reverse("!#C dna gnalacac");
```

To run it you need the [.NET 10 SDK](https://dotnet.microsoft.com/download)
and a checkout of this repository. This does not run inside Caca Studio,
because it needs .NET rather than CacaVM. From the `cacalang` folder:

```sh
dotnet build samples/interop
dotnet run --project src/Caca.Cli -- run samples/interop/hello.caca --ref samples/interop/bin/Debug/net10.0/Interop.dll
```

It prints:

```
Hello, World from C#!
cacalang and C#!
```

A call into C# is still a call. Underneath, values are placed where the other
side expects them, a return address is saved, the instruction pointer jumps
into the C# code, and a return brings it back. It is `CLL` and `RET` again,
between two languages instead of two labels.

---

## 13. Exercises

Work through these in Caca Studio. Step through each one in the debugger even
when it already works.

**CIL**

1. Change `add.cil` to multiply 6 by 7 instead. (`MUL`.)
2. Change `countdown.cil` to count *up* from 1 to 5. You will need a different
   test. Which one, and against what?
3. In `add.cil`, replace `X` with `BL` and add 200 and 100. Use `AL = 0x05` to
   print (it prints `B`). The answer is not 300. Why not? (Part 4, "Size
   matters".)
4. Extend `stack.cil` to push three letters and print them reversed.
5. Add a second subroutine to `call.cil` that prints a newline, and call it
   after the two stars.
6. Write a program that stores the letters `H` and `i` at addresses `0x0300`
   and `0x0301` with `MOM`, then prints them as text with `AL = 0x02`.
7. In `call.cil`, delete the first line (`JMP main`) and step through it. What
   happens, and why?

**cacalang**

8. Write a cacalang program that prints the numbers 1 to 10 with a `for` loop.
   Open it in the debugger and find the test and the jump in the CIL pane.
9. Write a function `double(n: int): int` and call it. Find its label, its
   `CLL` and its `RET` in the CIL pane.
10. Load **Examples > cacalang > FizzBuzz**, debug it, and watch `SP` as the
    program starts. How far does it move, and what do you think the space is
    for?

**C#** (needs the .NET SDK)

11. Add a method to `Hello.cs` that takes two `int`s and returns their sum,
    declare it in `hello.caca` with `extern func`, and print the result.

---

## 14. Glossary

| Term | Meaning |
|---|---|
| **Address** | The number of a location in memory |
| **Assembler** | The program that turns assembly text into bytes |
| **Assembly language** | A language where each line is one CPU instruction. CIL is one |
| **Bit** | A single 0 or 1 |
| **Byte** | Eight bits: a number from 0 to 255 |
| **Call stack** | The pile of return addresses that lets `RET` find its way back |
| **CIL** | The Caca Intermediate Language: CacaVM's assembly language |
| **Compiler** | A program that turns a high-level language into instructions |
| **Fetch-execute cycle** | The CPU's endless loop: fetch an instruction, do it, move on |
| **Flag** | The true-or-false result of the last test, read by `JMT` and `JMF` |
| **Hexadecimal** | Base 16, written with `0x`. Two hex digits are one byte |
| **Instruction pointer (`IP`)** | The register holding the address of the next instruction |
| **Interop** | One language calling code written in another |
| **Jump** | An instruction that changes the instruction pointer |
| **Label** | A name for a place in a program, replaced by its address |
| **Little-endian** | Storing a multi-byte number smallest part first |
| **Memory** | A long row of numbered byte-sized boxes |
| **Pointer** | A register or variable that holds an address |
| **Pop** | Take the top value off the stack |
| **Push** | Put a value on top of the stack |
| **Register** | A small, named storage box inside the CPU |
| **Return address** | Where a subroutine goes back to when it finishes |
| **Stack** | A region of memory used as a last-in, first-out pile |
| **Stack pointer (`SP`)** | The register holding the address of the top of the stack |
| **Subroutine** | A reusable piece of program, entered by a call and left by a return |
| **Virtual machine** | A computer built in software. CacaVM is one |

## Where next

- [CIL-Specification](CIL-Specification): every instruction, exactly.
- [CIL-Standard-Library](CIL-Standard-Library): everything `KEI` and `SWI` can do.
- `CacaVM/examples`: longer CIL programs, including recursion and a FizzBuzz.
- [Cacalang-Language](Cacalang-Language): the whole of cacalang.
- [Cacalang-Architecture](Cacalang-Architecture): how the compiler works, stage by stage.
