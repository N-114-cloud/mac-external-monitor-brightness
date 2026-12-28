#import <AppKit/AppKit.h>
int main(void){@autoreleasepool {
  for (int i=16;i<=512;i*=2) for (int p=1;p<=2;p++) {
    int n=i*p;
    NSBitmapImageRep *bmp=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:n pixelsHigh:n bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:bmp];
    NSAffineTransform *xf=[NSAffineTransform transform];[xf scaleBy:n/512.];[xf concat];
    NSBezierPath *bg=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(37,37,438,438) xRadius:103 yRadius:103];
    NSGradient *fill=[[NSGradient alloc] initWithStartingColor:[NSColor colorWithSRGBRed:0.08 green:0.22 blue:0.59 alpha:1] endingColor:[NSColor colorWithSRGBRed:0.17 green:0.67 blue:1 alpha:1]];
    [fill drawInBezierPath:bg angle:75];
    [NSColor.whiteColor setStroke];
    NSBezierPath *frame=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(94,163,324,225) xRadius:28 yRadius:28];
    frame.lineWidth=18;[frame stroke];
    NSBezierPath *stand=[NSBezierPath bezierPath];stand.lineCapStyle=NSLineCapStyleRound;stand.lineWidth=18;
    [stand moveToPoint:NSMakePoint(256,156)];[stand lineToPoint:NSMakePoint(256,124)];
    [stand moveToPoint:NSMakePoint(195,121)];[stand lineToPoint:NSMakePoint(317,121)];[stand stroke];
    [[NSColor colorWithSRGBRed:1 green:.86 blue:.37 alpha:1]set];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(213,233,86,86)]fill];
    NSBezierPath *rays=[NSBezierPath bezierPath];rays.lineWidth=14;rays.lineCapStyle=NSLineCapStyleRound;
    for(int j=0;j<8;j++){
      double a=j*M_PI/4; [rays moveToPoint:NSMakePoint(256+65*cos(a),276+65*sin(a))];
      [rays lineToPoint:NSMakePoint(256+82*cos(a),276+82*sin(a))];
    }[rays stroke];
    [NSGraphicsContext restoreGraphicsState];
    NSString *fn=[NSString stringWithFormat:@"build/Light.iconset/icon_%dx%d%@.png",i,i,p==1?@"":@"@2x"];
    if(![[bmp representationUsingType:NSBitmapImageFileTypePNG properties:@{}]writeToFile:fn atomically:YES])return 1;
  }
  return 0;
}}
