const std = @import("std");

pub const page = struct {
    content: ?[]u8,
    status_code: std.http.Status,
};

pub const net = struct {
    allocator: std.mem.Allocator,
    io: std.Io,

    pub fn init(gpa: std.mem.Allocator, io: std.Io) @This() {
        return .{ .allocator = gpa, .io = io };
    }

    pub fn getRaw(self: *@This(), url: []const u8) !page {
        var buffer = std.Io.Writer.Allocating.init(self.allocator);
        defer buffer.deinit();
        var client = std.http.Client{ .allocator = self.allocator, .io = self.io };
        defer client.deinit();

        const res = try client.fetch(.{
            .location = .{ .url = url },
            .method = .GET,
            .response_writer = &buffer.writer,
        });
        return .{
            .status_code = res.status,
            .content = try buffer.toOwnedSlice(),
        };
    }

    pub fn post(self: *@This(), url: []const u8, header: ?[]const u8, content: []const u8) !std.http.Client.FetchResult {
        var client = std.http.Client{
            .allocator = self.allocator,
            .io = self.io,
        };
        defer client.deinit();
        return try client.fetch(.{
            .location = .{ .uri = try std.Uri.parse(url) },
            .method = .POST,
            .headers = .{ .content_type = .{ .override = header orelse "application/json" } },
            .payload = content,
        });
    }

    // Ik its specific...
    // `msg` isn't compatible with `json_payload`
    pub fn sendDiscordWebhook(self: *@This(), wbhk: []const u8, msg: ?[]const u8, json_payload: ?[]const u8) !std.http.Client.FetchResult {
        const buf = try std.fmt.allocPrint(self.allocator, "{{\"content\":{f}}}", .{std.json.fmt(msg orelse "", .{})});
        defer self.allocator.free(buf);
        const chr: u8 = blk: {
            if (std.mem.findScalar(u8, wbhk, '?') != null) break :blk '&';
            break :blk '?';
        };
        const webhook = try self.allocator.print("{s}{c}wait=true", .{ wbhk, chr });
        defer self.allocator.free(webhook);
        return try self.post(webhook, null, json_payload orelse buf);
    }
};
