# csHxUtils

Just some utilities that I've pulled together when making some HaxeFlixel projects.

## Installation

Run `haxelib git csHxUtils git@github.com:CharcoalStyles/csHxUtils.git` in your terminal.

Add the following to your `project.xml` file:

```xml
<haxelib name="csHxUtils" />
```

## CsEmitter (particles)

Particles run through a list of *effect states*; when one's `lifespan` ends the next starts, then the particle dies and is recycled.
Any property is a list of `{t, value}` stops (t = 0..1 through the current state), via `ExtendedLerp`.

```haxe
var emitter = new CsEmitter();
add(emitter.activeMembers); // once, in your state

// 20 particles: explode outwards, then fly to the bar
emitter.burst(x, y, 20, () -> [
	CsEmitter.burstEmit(0xFFFF8800, 200), // preset; pass a ParticleProps as 3rd arg to override parts of it
	{
		lifespan: () -> FlxG.random.float(0.5, 0.75),
		target: (p) -> {origin: FlxPoint.get(p.x, p.y), target: FlxPoint.get(bar.x, bar.y), easeName: "cubeIn"},
		scaleExtended: () -> [{t: 0, value: FlxPoint.get(1, 1)}, {t: 1, value: FlxPoint.get(0.5, 0.5)}]
	}
]);
```

**States vs overrides:** each array element is a *separate state that plays after the previous one*. To tweak the preset instead (same state, different values), pass a `ParticleProps` as `burstEmit`'s 3rd argument; one array element, props replaced by name:

```haxe
emitter.burst(x, y, 20, () -> [
	CsEmitter.burstEmit(0xFFFF8800, 500, {
		lifespan: () -> FlxG.random.float(0.1, 0.3),
		scaleExtended: () -> [{t: 0, value: FlxPoint.get(10, 10)}, {t: 1, value: FlxPoint.get(0.1, 0.1)}]
	})
]);
```

`burst` takes a function (`() -> states`) so each particle rolls its own random values. For one particle use `emitter.emit(x, y).setEffectStates([...])`.
Other props: `alphaExtended`, `colourExtended`, `velocityExtended`, `accelerationExtended`, `angularVelocityExtended`, `onComplete`, `customUpdate`. `easeName` is any `FlxEase` name as a string ("quadOut", ...).
