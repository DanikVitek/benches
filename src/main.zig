const std = @import("std");
const zbench = @import("zbench");

pub fn main() !void {
    var bench = zbench.Benchmark.init(std.heap.page_allocator, .{});
    defer bench.deinit();

    const manual_benches = [_]BenchmarkManualCounting{
        .{ .bit_length = 0 },
        .{ .bit_length = 8 },
        .{ .bit_length = 16 },
        .{ .bit_length = 32 },
        .{ .bit_length = 64 },
        .{ .bit_length = 128 },
        .{ .bit_length = 256 },
        .{ .bit_length = 512 },
        .{ .bit_length = 1024 },
    };
    const popcount_benches = [_]BenchmarkPopcount{
        .{ .bit_length = 0 },
        .{ .bit_length = 8 },
        .{ .bit_length = 16 },
        .{ .bit_length = 32 },
        .{ .bit_length = 64 },
        .{ .bit_length = 128 },
        .{ .bit_length = 256 },
        .{ .bit_length = 512 },
        .{ .bit_length = 1024 },
    };

    inline for (manual_benches) |b| {
        try bench.addParam(
            std.fmt.comptimePrint("Manual counting ({d})", .{b.bit_length}),
            &b,
            .{},
        );
    }
    inline for (popcount_benches) |b| {
        try bench.addParam(
            std.fmt.comptimePrint("Popcount ({d})", .{b.bit_length}),
            &b,
            .{},
        );
    }
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();

    var writer = std.io.bufferedWriter(std.io.getStdOut().writer());

    var total_progress = std.Progress.start(.{
        .root_name = "Total",
    });
    defer total_progress.end();

    try zbench.prettyPrintHeader(writer.writer());

    var iter = try bench.iterator();
    var bench_progress = total_progress.start("Benchmark", 0);
    defer bench_progress.end();
    while (try iter.next()) |step| switch (step) {
        .progress => |p| {
            bench_progress.setEstimatedTotalItems(p.total_runs);
            bench_progress.setCompletedItems(p.completed_runs);
            total_progress.setEstimatedTotalItems(p.total_benchmarks);
            total_progress.setCompletedItems(p.completed_benchmarks);
        },
        .result => |x| {
            defer x.deinit();

            try x.prettyPrint(arena.allocator(), writer.writer(), true);
            _ = arena.reset(.retain_capacity);
        },
    };

    try writer.flush();
}

const BenchmarkManualCounting = struct {
    bit_length: usize,

    pub fn run(self: BenchmarkManualCounting, allocator: std.mem.Allocator) void {
        var bitset = std.DynamicBitSet.initEmpty(allocator, self.bit_length) catch |err| {
            std.debug.panic("Failed to initialize bitset: {}", .{err});
        };
        var count: usize = 0;
        for (0..self.bit_length) |i| {
            if (i % 2 == 0) {
                bitset.set(i);
                count += 1;
            }
        }
        std.mem.doNotOptimizeAway(count);
    }
};

const BenchmarkPopcount = struct {
    bit_length: usize,

    pub fn run(self: BenchmarkPopcount, allocator: std.mem.Allocator) void {
        var bitset = std.DynamicBitSet.initEmpty(allocator, self.bit_length) catch |err| {
            std.debug.panic("Failed to initialize bitset: {}", .{err});
        };
        defer bitset.deinit();

        for (0..self.bit_length) |i| {
            if (i % 2 == 0) {
                bitset.set(i);
            }
        }
        std.mem.doNotOptimizeAway(bitset.count());
    }
};
