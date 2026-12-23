defmodule LCDTest do
  # `:lcd` in Erlang against its NIFs (src/lcd_nif.c, built for the host by test/nif): the same ops for the same call
  use ExUnit.Case, async: true

  setup_all do
    bin = Path.join(System.tmp_dir!(), "lcd_nif_#{System.unique_integer([:positive])}")
    {out, status} = System.cmd("cc", ~w(-Wall -Wno-unused -Itest/nif -Isrc test/nif/main.c -o #{bin}), stderr_to_stdout: true)
    assert status == 0, out
    on_exit(fn -> File.rm(bin) end)
    {:ok, nif: fn args -> System.cmd(bin, Enum.map(args, &to_string/1)) |> elem(0) |> String.split() |> Enum.map(&number/1) end}
  end

  defp number("error"), do: :error
  defp number(s), do: String.to_integer(s)

  test "rectangles, cut at the screen's edges", %{nif: nif} do
    for [x, y, w, h, c] = args <- [
          [0, 0, 480, 320, 0], [16, 148, 114, 78, 0x31EC], [-5, -7, 20, 20, 0xFFFF], [470, 310, 100, 100, 1], [480, 0, 5, 5, 1], [3, 3, 0, 4, 1], [-9, 0, 9, 9, 1]
        ],
        do: assert(:lcd.fill_ops(x, y, w, h, c) == nif.(["fill" | args]), inspect(args))
  end

  test "text: every character, the scales, the right edge", %{nif: nif} do
    ascii = for c <- 32..126, into: "", do: <<c>>
    cases = for(part <- for(<<p::binary-size(19) <- ascii>>, do: p), do: [0, 0, part, 0xFFFF, 0, 1]) ++ for(s <- 1..8, do: [7, 11, "8g~", 0x07E0, 0x1234, s]) ++ [[470, 0, "x", 1, 2, 1], [0, 288, "\tq\d", 1, 2, 1]]

    for [x, y, t, f, b, s] = args <- cases do
      {next, ops} = :lcd.text_ops(x, y, t, f, b, s)
      assert ops ++ [next] == nif.(["text" | args]), inspect(args)
    end
  end

  test "text below the screen or of another scale is refused", %{nif: nif} do
    for [x, y, t, f, b, s] = args <- [[0, 289, "a", 1, 2, 1], [0, 0, "a", 1, 2, 9], [0, 0, "a", 1, 2, 0], [-1, 0, "a", 1, 2, 1]] do
      assert :error in nif.(["text" | args])
      assert_raise ArgumentError, fn -> :lcd.text_ops(x, y, t, f, b, s) end
    end
  end

  test "a touch's position from its raw values", %{nif: nif} do
    :rand.seed(:exsss, 1)

    for _ <- 1..200 do
      raw = for _ <- 1..10, do: :rand.uniform(4096) - 1
      {xs, ys} = {Enum.take_every(raw, 2), Enum.take_every(tl(raw), 2)}
      [y, x | _] = nif.(["touch", 500] ++ raw ++ [0]) |> Enum.reverse()
      assert :lcd.position(xs, ys) == {x, y}
    end
  end
end
