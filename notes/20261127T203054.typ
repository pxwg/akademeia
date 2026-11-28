#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 仿射空间 <20261127T203054>

仿射空间是去除了原点的@zk:20261127T195124:0。

设 $V$ 是 $RR$ 上的@zk:20261127T195124:0[]。以 $V$ 为平移空间的*仿射空间*是一个非空集合 $A$，配有平移运算 $A times V -> A$，记为 $(P, v) |-> P + v$。对任意 $P in A$ 和 $u, v in V$，平移满足
$
  P + 0 = P, quad (P + u) + v = P + (u + v).
$
此外，对任意两点 $P, Q in A$，存在唯一的 $v in V$ 使得 $P + v = Q$。这个从 $P$ 指向 $Q$ 的位移记为 $Q - P$。

选定一点 $O in A$ 为原点后，可以用位矢 $P - O in V$ 表示每一点 $P$。原点可以任意选取，两点之间的位移 $Q - P$ 由这两点确定。若 $V$ 是 $n$ 维的，则称 $A$ 为 $n$ 维仿射空间。我们用 $AA^(n)_(RR)$ 表示以 $RR^n$ 为平移空间的标准仿射空间。
