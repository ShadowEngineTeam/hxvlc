package hxvlc.openfl;

#if openfl
import lime.utils.UInt8Array;

import openfl.display3D.Context3D;
import openfl.display3D.textures.TextureBase;

/** This class is a texture that extends TextureBase for efficient video frame rendering. */
@:access(openfl.display3D.Context3D)
class Texture extends TextureBase
{
	@:noCompletion
	private var __frameSize:Int = 0;

	/**
	 * Initializes a Texture object.
	 * 
	 * @param context The context to use for texture operations.
	 * @param width The width dimension to allocate for the texture.
	 * @param height The height dimension to allocate for the texture.
	 */
	public function new(context:Context3D, width:Int, height:Int):Void
	{
		super(context);

		__width = width;

		__height = height;

		__frameSize = width * height * 4;

		__textureID = __context.bgfx.createTexture2D(__width, __height, false, 1, __internalFormat, __context.bgfx.TEXTURE_RT, null);
	}

	/**
	 * Updates the texture content with new data from a typed array.
	 * 
	 * @param data The new pixel data.
	 */
	public function uploadFromTypedArray(data:UInt8Array):Void
	{
		if (data.length != __frameSize)
			return;

		__context.bgfx.updateTexture2D(__textureID, 0, 0, 0, 0, __width, __height, __context.bgfx.copy(data));
	}

	@:noCompletion
	private override function __setSamplerState(state:openfl.display._internal.SamplerState):Bool
	{
		if (super.__setSamplerState(state))
		{
			if (state != null && state.filter != null)
			{
				switch (state.filter)
				{
					case ANISOTROPIC2X, ANISOTROPIC4X, ANISOTROPIC8X, ANISOTROPIC16X:
						__samplerStateFlags |= __context.bgfx.SAMPLER_MAG_ANISOTROPIC;
						__samplerStateFlags |= __context.bgfx.SAMPLER_MIN_ANISOTROPIC;
					default:
				}
			}

			return true;
		}

		return false;
	}
}
#end
