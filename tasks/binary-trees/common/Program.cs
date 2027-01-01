// binary-trees: specification in joulemark/samples, tasks/binary-trees/README.md
using System;
using System.Globalization;

internal sealed class Node
{
    private readonly Node left, right;

    private Node(Node left, Node right)
    {
        this.left = left;
        this.right = right;
    }

    // A perfect binary tree; every node is a separate allocation.
    public static Node Build(int depth) =>
        depth == 0 ? new Node(null, null) : new Node(Build(depth - 1), Build(depth - 1));

    public int Check() => left == null ? 1 : 1 + left.Check() + right.Check();
}

internal static class Program
{
    private const int MinDepth = 4;

    // Upper bound for the untrusted argument; keeps memory use and all counts in range.
    private const int DepthLimit = 26;

    private static int Main(string[] args)
    {
        if (args.Length != 1 || !int.TryParse(args[0], NumberStyles.None, CultureInfo.InvariantCulture, out var n)
            || n > DepthLimit)
        {
            return 2;
        }

        var maxDepth = Math.Max(n, MinDepth + 2);

        var stretchDepth = maxDepth + 1;
        Console.WriteLine($"stretch tree of depth {stretchDepth}\t check: {Node.Build(stretchDepth).Check()}");

        var longLived = Node.Build(maxDepth);

        for (var depth = MinDepth; depth <= maxDepth; depth += 2)
        {
            var count = 1 << (maxDepth - depth + MinDepth);
            long check = 0;
            for (var i = 0; i < count; i++)
            {
                check += Node.Build(depth).Check();
            }
            Console.WriteLine($"{count}\t trees of depth {depth}\t check: {check}");
        }

        Console.WriteLine($"long lived tree of depth {maxDepth}\t check: {longLived.Check()}");
        return 0;
    }
}
