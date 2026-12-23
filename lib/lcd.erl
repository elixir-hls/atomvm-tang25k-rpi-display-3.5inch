%% The 3.5inch RPi Display (ILI9486, 480 x 320, RGB565) and its touch panel (XPT2046), through the
%% drawing engine's CPU port (gateware/hls_ili9486.py): a call puts ops into the engine's FIFO and
%% returns (fill/5, text/6), the pixels go out after. From one process at a time.
%%
%% On AtomVM the NIFs of src/lcd_nif.c take these functions' place; the BEAM runs them as they are,
%% on the port's registers.
-module(lcd).
-export([init/0, fill/5, text/6, touch/0, wait/0, ops/1, clock/1]).
-ifdef(TEST).
-export([fill_ops/5, text_ops/6, position/2]).
-endif.

-define(W, 480).
-define(H, 320).
-define(FONT_W, 16).
-define(FONT_H, 32).

%% the ops (gateware/lcd_engine.py), and the bit that ends a transaction
-define(COLS(A, B), ((3 bsl 28) bor ((A) bsl 9) bor (B))).
-define(ROWS(A, B), ((4 bsl 28) bor ((A) bsl 9) bor (B))).
-define(FG(C), ((5 bsl 28) bor (C))).
-define(BG(C), ((6 bsl 28) bor (C))).
-define(FILL(N), ((7 bsl 28) bor (N))).
-define(BITS16(B), ((8 bsl 28) bor (15 bsl 16) bor (B))).
-define(TOUCH(C), ((11 bsl 28) bor (C))).
-define(LAST, (1 bsl 27)).

-define(READY, 1).
-define(IDLE, 2).
-define(PENIRQ, 4).
-define(VALID, (1 bsl 16)).

%% Set the panel up again (landscape 480 x 320) and clear it to black, as the engine does after
%% reset; returns once done (~0.5 s).
-spec init() -> ok.
init() ->
    wait(),
    write(init, 1),
    until(?READY).

%% A W x H rectangle at X, Y in Color (RGB565).
-spec fill(integer(), integer(), integer(), integer(), 0..65535) -> ok.
fill(X, Y, W, H, Color) -> push(fill_ops(X, Y, W, H, Color)).

%% Text in the 16 x 32 font, each pixel Scale x Scale (ASCII; others as '?'); stops at the
%% right edge. Returns the x after the text.
-spec text(integer(), integer(), binary(), 0..65535, 0..65535, 1..8) -> integer().
text(X, Y, Text, Fg, Bg, Scale) ->
    {Next, Ops} = text_ops(X, Y, Text, Fg, Bg, Scale),
    push(Ops),
    Next.

%% {X, Y} on the screen while the panel is pressed, else false.
-spec touch() -> {integer(), integer()} | false.
touch() ->
    case read(status) band ?PENIRQ of
        0 ->
            %% the ops before it out (their time is not the touch's), what a reading that timed out left dropped
            wait(),
            drop_values(),
            push([?TOUCH(16#b1)] ++ lists:append(lists:duplicate(5, [?TOUCH(16#d1), ?TOUCH(16#91)])) ++ [?TOUCH(16#90) bor ?LAST]),
            case values(12, erlang:monotonic_time(millisecond) + 100, []) of
                [Z1 | Rest] when Z1 >= 80 -> position(every_other(Rest), every_other(tl(Rest)));
                %% no answer, or too light: the position is not reliable
                _ -> false
            end;
        _ ->
            false
    end.

%% Until the CPU's ops are all out.
-spec wait() -> ok.
wait() -> until(?IDLE).

%% Any ops (32-bit integers, gateware/lcd_engine.py); the last ends the transaction (bit 27).
-spec ops([0..4294967295]) -> ok.
ops(Ops) ->
    %% all checked first: a bad one must not leave a transaction open
    case lists:all(fun(Op) -> is_integer(Op) andalso Op >= 0 andalso Op =< 16#ffffffff end, Ops) of
        true -> push(Ops);
        false -> erlang:error(badarg)
    end.

%% The LCD's SCLK, the SoC's clock divided: from reset at most 16.7 MHz (3 at 50 MHz, 6 at 100 MHz).
-spec clock(2..255) -> ok.
clock(Div) when is_integer(Div), Div >= 2, Div =< 255 ->
    wait(),
    write('div', Div).

%% -- the ops --

fill_ops(X0, Y0, W0, H0, Color) ->
    {X, Y} = {max(X0, 0), max(Y0, 0)},
    {W, H} = {min(X0 + W0, ?W) - X, min(Y0 + H0, ?H) - Y},
    if
        W > 0, H > 0 -> window(X, Y, W, H) ++ [?FG(Color band 16#ffff), ?FILL(W * H) bor ?LAST];
        true -> []
    end.

text_ops(X, Y, Text, Fg, Bg, Scale)
        when Scale >= 1, Scale =< 8, X >= 0, Y >= 0, Y + ?FONT_H * Scale =< ?H, is_binary(Text) ->
    text_ops(X, Y, binary_to_list(Text), Fg band 16#ffff, Bg band 16#ffff, Scale, []);
text_ops(_, _, _, _, _, _) ->
    erlang:error(badarg).

text_ops(X, Y, [C | Text], Fg, Bg, Scale, Done) when X + ?FONT_W * Scale =< ?W ->
    Char = if C >= 32, C =< 126 -> C; true -> $? end,
    Bits = [?BITS16(B) || Row <- lcd_font:rows(Char), Wide <- [widen(Row, Scale)], _ <- lists:seq(1, Scale), B <- Wide],
    {Front, [Last]} = lists:split(length(Bits) - 1, Bits),
    %% a character a transaction
    Ops = window(X, Y, ?FONT_W * Scale, ?FONT_H * Scale) ++ [?FG(Fg), ?BG(Bg) | Front] ++ [Last bor ?LAST],
    text_ops(X + ?FONT_W * Scale, Y, Text, Fg, Bg, Scale, [Ops | Done]);
text_ops(X, _, _, _, _, _, Done) ->
    {X, lists:append(lists:reverse(Done))}.

%% 16 pixels, each Scale times, by 16
widen(Row, 1) -> [Row];
widen(Row, Scale) ->
    All = << <<(if Bit =:= 1 -> 16#ff; true -> 0 end):Scale>> || <<Bit:1>> <= <<Row:16>> >>,
    [B || <<B:16>> <= All].

%% the window: pixels follow
window(X, Y, W, H) -> [?COLS(X, X + W - 1), ?ROWS(Y, Y + H - 1)].

%% five readings of raw X and Y; screen x follows raw Y reversed, y raw X
position(Xs, Ys) ->
    {clamp(40 + (3610 - median(Ys)) * 400 div 3110, ?W - 1), clamp(40 + (median(Xs) - 665) * 240 div 2735, ?H - 1)}.

median(Five) -> lists:nth(3, lists:sort(Five)).
clamp(V, Most) -> max(0, min(V, Most)).

every_other([V, _ | Rest]) -> [V | every_other(Rest)];
every_other(Rest) -> Rest.

%% -- the port --

push([]) -> ok;
push(Ops) -> push(Ops, read(room)).

push([], _) -> ok;
push(Ops, 0) -> push(Ops, read(room));
push([Op | Ops], Room) ->
    write(op, Op),
    push(Ops, Room - 1).

until(Bit) ->
    case read(status) band Bit of
        0 -> timer:sleep(1), until(Bit);
        _ -> ok
    end.

values(0, _, Got) -> lists:reverse(Got);
values(N, Until, Got) ->
    case read(touch) of
        V when V band ?VALID =/= 0 ->
            write(touch_pop, 1),
            values(N - 1, Until, [V band 16#fff | Got]);
        _ ->
            case erlang:monotonic_time(millisecond) > Until of
                true -> timeout;
                false -> erlang:yield(), values(N, Until, Got)
            end
    end.

drop_values() ->
    case read(touch) band ?VALID of
        0 -> ok;
        _ -> write(touch_pop, 1), drop_values()
    end.

read(Name) -> (hw_kernels:runtime()):reg_read(hw_kernels:reg(hls_ili9486, Name)).
write(Name, Value) -> (hw_kernels:runtime()):reg_write(hw_kernels:reg(hls_ili9486, Name), Value).
