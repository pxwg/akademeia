#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["physics", "math"]
= 爱因斯坦求和约定 <20261127T215713>

#let red-index(body) = context {
  let ink = rgb("#d32f2f")
  if target() == "html" {
    html.elem("mstyle", attrs: (mathcolor: ink.to-hex()), body)
  } else {
    text(fill: ink, body)
  }
}

重复指标代表全范围求和。举例而言，我们可以写
$
  sum_(i=1)^(n) A_(i) B^(i) := A_(#red-index($i$)) B^(#red-index($i$)),
$
其中被求和的重复指标是被标红处理的 $#red-index($i$)$。

在最严格的用例 (例如，广义相对论) 之中，重复指标必须一上一下交替排布。例如，写法 $A_(#red-index($i$)) B^(#red-index($i$))$ 和 $A^(#red-index($i$)) B_(#red-index($i$))$ 是合法的，而 $A_(#red-index($i$)) B_(#red-index($i$))$ 则不合法 (或者需要声明其不使用@zk:20261127T215713，即实际上的含义是 $A_(i) B_(i)$——两个标量的普通乘法)。
