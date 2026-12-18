package csHxUtils.entities;

import flixel.FlxG;
import flixel.effects.particles.FlxParticle;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxEase.EaseFunction;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import csHxUtils.ExtendedLerp;

typedef ParticleProps =
{
	?lifespan:() -> Float,
	?accelerationExtended:() -> Array<ExtendedLerpStop<FlxPoint>>,
	?angularVelocityExtended:() -> Array<ExtendedLerpStop<Float>>,
	?velocityExtended:() -> Array<ExtendedLerpStop<FlxPoint>>,
	?scaleExtended:() -> Array<ExtendedLerpStop<FlxPoint>>,
	?colourExtended:() -> Array<ExtendedLerpStop<FlxColor>>,
	?alphaExtended:() -> Array<ExtendedLerpStop<Float>>,
	?onComplete:(particle:CsParticle) -> Void,
	?customUpdate:(particle:CsParticle) -> Void,
	?target:(particle:CsParticle) -> TargetProps
}

typedef TargetProps =
{
	origin:FlxPoint,
	target:FlxPoint,
	?easeName:String,
}

typedef ParticleSequence = Array<ParticleProps>;

/**
 * Particle emitter with sequenced "effect states". Add `activeMembers` to your state, then:
 *
 * ```haxe
 * emitter.burst(x, y, 20, () -> [
 *     CsEmitter.burstEmit(0xFFFF8800, 200),  // state 1: explode outwards
 *     {                                      // state 2: fly to a point
 *         lifespan: () -> 0.6,
 *         target: (p) -> {origin: FlxPoint.get(p.x, p.y), target: FlxPoint.get(bar.x, bar.y), easeName: "cubeIn"}
 *     }
 * ]);
 * ```
 *
 * Each array element is a separate state played after the previous one. To tweak the preset instead,
 * pass a ParticleProps as burstEmit's 3rd argument.
 *
 * `burst` takes a factory (`() -> states`) because values like burstEmit's random velocity are
 * rolled when the props are built, so each particle needs its own set. Use `emit` + `setEffectStates`
 * for a single particle.
 */
class CsEmitter
{
	public var activeMembers:FlxTypedGroup<CsParticle>;

	public function new()
	{
		activeMembers = new FlxTypedGroup<CsParticle>();
	}

	/** Reuses a dead particle if there is one, otherwise creates a new one. Dead particles kill themselves. */
	public function emit(x:Float, y:Float):CsParticle
	{
		var particle = activeMembers.recycle(CsParticle, () -> new CsParticle());
		particle.reset(x, y);
		return particle;
	}

	public function burst(x:Float, y:Float, count:Int, states:() -> Array<ParticleProps>)
	{
		for (_ in 0...count)
			emit(x, y).setEffectStates(states());
	}

	public static function burstEmit(color:FlxColor, ?radiiMax:Float = 600, ?overwriteProps:ParticleProps = null):ParticleProps
	{
		var initVel = FlxPoint.get(FlxG.random.float(-1, 1), FlxG.random.float(-1, 1)).normalize() * FlxG.random.float(0.5, 1) * radiiMax;
		var props:ParticleProps = {
			lifespan: () -> FlxG.random.float(1, 1.5),
			velocityExtended: () -> [
				{
					t: 0,
					value: initVel
				},
				{
					t: 1,
					value: initVel.clone() * 0.1
				}
			],
			scaleExtended: () -> [
				{
					t: 0,
					value: FlxPoint.get(1, 1)
				},
				{
					t: 1,
					value: FlxPoint.get(0.25, 0.25)
				}
			],
			colourExtended: () -> [
				{
					t: 0,
					value: color
				},
				{
					t: 1,
					value: color.getDarkened(0.6)
				}
			],
			alphaExtended: () -> [
				{
					t: 0,
					value: 1
				},
				{
					t: 0.8,
					value: 0.7
				},
				{
					t: 1,
					value: 0
				}
			],
		};

		if (overwriteProps != null)
		{
			props = joinProps(props, overwriteProps);
		}

		return props;
	}

	static function joinProps(props:ParticleProps, overrideProps:ParticleProps):ParticleProps
	{
		for (f in Reflect.fields(overrideProps))
		{
			var v = Reflect.field(overrideProps, f);
			if (v != null)
				Reflect.setField(props, f, v);
		}
		return props;
	}
}

class CsParticle extends FlxParticle
{
	public var onComplete:(particle:CsParticle) -> Void;
	public var customUpdate:(particle:CsParticle) -> Void;

	public var accelerationExtended:Array<ExtendedLerpStop<FlxPoint>> = null;
	public var alphaExtended:Array<ExtendedLerpStop<Float>> = null;
	public var angularVelocityExtended:Array<ExtendedLerpStop<Float>> = null;
	public var colourExtended:Array<ExtendedLerpStop<FlxColor>> = null;
	public var velocityExtended:Array<ExtendedLerpStop<FlxPoint>> = null;
	public var scaleExtended:Array<ExtendedLerpStop<FlxPoint>> = null;
	public var target:TargetProps;

	private var effectStates:Array<ParticleProps> = [];
	private var currentEffectState:Int = 0;

	public function new()
	{
		super();
		makeGraphic(10, 10, 0xFFFFFFFF);
		kill();
	}

	public function setEffectStates(es:Array<ParticleProps>)
	{
		effectStates = es;
		currentEffectState = 0;

		if (effectStates.length == 0)
			throw "No effect states provided";

		var thisState = effectStates[currentEffectState];
		assignOverrides(thisState);
	}

	override public function update(elapsed:Float)
	{
		if (age + elapsed >= lifespan && lifespan != 0)
		{
			currentEffectState++;
			if (currentEffectState < effectStates.length)
			{
				resetProps();
				assignOverrides(effectStates[currentEffectState]);
				age = 0;
			}
			else
			{
				if (onComplete != null)
				{
					onComplete(this);
				}
			}
		}

		super.update(elapsed);

		if (alphaExtended != null)
		{
			this.alpha = ExtendedLerp.flerp(alphaExtended, age / lifespan);
		}
		if (scaleExtended != null)
		{
			ExtendedLerp.fPlerp(scaleExtended, age / lifespan, this.scale);
		}

		if (accelerationExtended != null)
		{
			ExtendedLerp.fPlerp(accelerationExtended, percent, this.acceleration);
		}
		if (angularVelocityExtended != null)
		{
			this.angularVelocity = ExtendedLerp.flerp(angularVelocityExtended, percent);
		}
		if (colourExtended != null)
		{
			this.color = ExtendedLerp.clerp(colourExtended, percent);
		}
		if (velocityExtended != null)
		{
			ExtendedLerp.fPlerp(velocityExtended, percent, this.velocity);
		}

		if (target != null)
		{
			var easeed = getEase(target.easeName, percent);

			x = FlxMath.lerp(target.origin.x, target.target.x, easeed);
			y = FlxMath.lerp(target.origin.y, target.target.y, easeed);
		}

		if (customUpdate != null)
		{
			customUpdate(this);
		}
	}

	private function assignOverrides(props:ParticleProps)
	{
		if (props.accelerationExtended != null)
		{
			accelerationExtended = props.accelerationExtended();
		}
		if (props.angularVelocityExtended != null)
		{
			angularVelocityExtended = props.angularVelocityExtended();
		}
		if (props.velocityExtended != null)
		{
			velocityExtended = props.velocityExtended();
		}
		if (props.scaleExtended != null)
		{
			scaleExtended = props.scaleExtended();
		}
		if (props.colourExtended != null)
		{
			colourExtended = props.colourExtended();
		}
		if (props.alphaExtended != null)
		{
			alphaExtended = props.alphaExtended();
		}
		if (props.lifespan != null)
		{
			lifespan = props.lifespan();
		}
		if (props.customUpdate != null)
		{
			customUpdate = props.customUpdate;
		}
		if (props.onComplete != null)
		{
			onComplete = props.onComplete;
		}
		if (props.target != null)
		{
			target = props.target(this);
		}
	}

	override function reset(X:Float, Y:Float)
	{
		super.reset(X, Y);
		// recycled particles keep their last look, so restore defaults (not in resetProps: a state change should keep it)
		alpha = 1;
		color = FlxColor.WHITE;
		scale.set(1, 1);
		angle = 0;
		acceleration.set();
		effectStates = [];
		currentEffectState = 0;
		resetProps();
	}

	function resetProps()
	{
		alphaRange.active = false;
		colorRange.active = false;
		velocityRange.active = false;
		scaleRange.active = false;
		angularVelocityRange.active = false;

		lifespan = 1;

		alphaExtended = null;
		colourExtended = null;
		velocityExtended = null;
		scaleExtended = null;
		angularVelocityExtended = null;
		accelerationExtended = null;
		onComplete = null;
		customUpdate = null;
		target = null;
	}

	static var eases:Map<String, EaseFunction> = [
		"backIn" => FlxEase.backIn, "backInOut" => FlxEase.backInOut, "backOut" => FlxEase.backOut,
		"bounceIn" => FlxEase.bounceIn, "bounceInOut" => FlxEase.bounceInOut, "bounceOut" => FlxEase.bounceOut,
		"circIn" => FlxEase.circIn, "circInOut" => FlxEase.circInOut, "circOut" => FlxEase.circOut,
		"cubeIn" => FlxEase.cubeIn, "cubeInOut" => FlxEase.cubeInOut, "cubeOut" => FlxEase.cubeOut,
		"elasticIn" => FlxEase.elasticIn, "elasticInOut" => FlxEase.elasticInOut, "elasticOut" => FlxEase.elasticOut,
		"expoIn" => FlxEase.expoIn, "expoInOut" => FlxEase.expoInOut, "expoOut" => FlxEase.expoOut,
		"quadIn" => FlxEase.quadIn, "quadInOut" => FlxEase.quadInOut, "quadOut" => FlxEase.quadOut,
		"quartIn" => FlxEase.quartIn, "quartInOut" => FlxEase.quartInOut, "quartOut" => FlxEase.quartOut,
		"quintIn" => FlxEase.quintIn, "quintInOut" => FlxEase.quintInOut, "quintOut" => FlxEase.quintOut,
		"sineIn" => FlxEase.sineIn, "sineInOut" => FlxEase.sineInOut, "sineOut" => FlxEase.sineOut,
		"smoothStepIn" => FlxEase.smoothStepIn, "smoothStepInOut" => FlxEase.smoothStepInOut, "smoothStepOut" => FlxEase.smoothStepOut,
		"smootherStepIn" => FlxEase.smootherStepIn, "smootherStepInOut" => FlxEase.smootherStepInOut, "smootherStepOut" => FlxEase.smootherStepOut,
	];

	/** Unknown or null names are linear. */
	function getEase(ease:Null<String>, t:Float):Float
	{
		var f = ease == null ? null : eases.get(ease);
		return f == null ? t : f(t);
	}
}
