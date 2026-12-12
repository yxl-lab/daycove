import CoreGraphics

public enum ScreenLayout {
    /// AppKit coordinates, with a bottom-left origin. Never draw inside the cutout.
    public static func anchor(frame: CGRect, builtIn: Bool, safeTop: CGFloat,
                              left: CGRect?, right: CGRect?) -> CGPoint? {
        guard builtIn, safeTop > 0, let left, let right, !left.isEmpty, !right.isEmpty,
              left.maxX < right.minX else { return nil }
        return CGPoint(x: (left.maxX + right.minX) / 2, y: frame.maxY - safeTop)
    }

    public static func panel(size: CGSize, below point: CGPoint, in frame: CGRect) -> CGRect {
        let minX = frame.minX + 8
        let maxX = frame.maxX - size.width - 8
        return CGRect(x: max(minX, min(point.x - size.width / 2, maxX)).rounded(),
                      y: max(frame.minY + 8, point.y - size.height).rounded(),
                      width: size.width, height: size.height)
    }
}
