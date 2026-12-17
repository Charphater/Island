import SwiftUI

// Draw a single silhouette so the expanding shoulders and pointer boundary agree.
struct IslandOutline: Shape {
    let layout: ScreenLayout
    let progress: CGFloat

    func path(in rect: CGRect) -> Path {
        let h = layout.hasNotch ? layout.notchHeight : layout.barHeight
        let r = min(10, h * 0.36)
        let lip = min(6, h * 0.24)
        let half = layout.collapsedSize.width / 2 - lip
        let extra = max(0, rect.height - h)
        let k: CGFloat = 0.552285
        var path = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x, y: rect.minY + y) }
        // The small concave corners join the screen edge like a camera housing.
        path.move(to: pt(-half-lip, 0))
        path.addLine(to: pt(half+lip, 0))
        path.addCurve(to: pt(half,lip), control1: pt(half+lip*(1-k),0), control2: pt(half,lip*(1-k)))
        if extra <= r {
            let y = rect.height
            path.addLine(to: pt(half,y-r))
            path.addCurve(to: pt(half-r,y), control1: pt(half,y-r+k*r), control2: pt(half-r+k*r,y))
            path.addLine(to: pt(-half+r,y))
            path.addCurve(to: pt(-half,y-r), control1: pt(-half+r-k*r,y), control2: pt(-half,y-r+k*r))
        } else {
            let growth = extra - r
            let bend = min(1, growth / 26)
            let corner = min(growth * 0.44, 31)
            let lower = min(31, r + growth * 0.44)
            let shoulder = half + 10 * bend
            let wing = half + (rect.width / 2 - half) * growth / extra * (layout.expandedSize.height - h) / (layout.expandedSize.height - h - r)
            path.addLine(to: pt(half,h-r))
            path.addCurve(to: pt(shoulder,h), control1: pt(half,h-4*bend), control2: pt(shoulder-7*bend,h))
            path.addLine(to: pt(wing-corner,h))
            path.addCurve(to: pt(wing,h+corner), control1: pt(wing-corner*0.29,h), control2: pt(wing,h+corner*0.29))
            let bottom = rect.height
            path.addLine(to: pt(wing,bottom-lower))
            path.addCurve(to: pt(wing-lower,bottom), control1: pt(wing,bottom-lower*(0.448-0.158*bend)), control2: pt(wing-lower*(0.448-0.158*bend),bottom))
            path.addLine(to: pt(-wing+lower,bottom))
            path.addCurve(to: pt(-wing,bottom-lower), control1: pt(-wing+lower*(0.448-0.158*bend),bottom), control2: pt(-wing,bottom-lower*(0.448-0.158*bend)))
            path.addLine(to: pt(-wing,h+corner))
            path.addCurve(to: pt(-wing+corner,h), control1: pt(-wing,h+corner*0.29), control2: pt(-wing+corner*0.29,h))
            path.addLine(to: pt(-shoulder,h))
            path.addCurve(to: pt(-half,h-r), control1: pt(-shoulder+7*bend,h), control2: pt(-half,h-4*bend))
        }
        path.addLine(to: pt(-half,lip))
        path.addCurve(to: pt(-half-lip,0), control1: pt(-half,lip*(1-k)), control2: pt(-half-lip*(1-k),0))
        path.closeSubpath()
        return path
    }
}
