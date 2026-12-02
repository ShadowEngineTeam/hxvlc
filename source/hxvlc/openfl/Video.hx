package hxvlc.openfl;

#if (openfl && !webassembly)
import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.BytesData;
import haxe.io.Path;

import hxvlc.impl.Instance;
import hxvlc.impl.Media;
import hxvlc.impl.MediaPlayer;
import hxvlc.impl.Stats;
import hxvlc.impl.TrackDescription;
import hxvlc.impl.events.MediaEvents;
import hxvlc.impl.events.MediaPlayerEvents;
import hxvlc.impl.output.AudioOutput;
import hxvlc.impl.output.VideoOutput;
import hxvlc.openfl.Location;
import hxvlc.util.Handle;
import hxvlc.util.MainLoop;

import lime.app.Event;
import lime.utils.UInt8Array;

import openfl.Lib;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.utils.Assets;

import sys.FileSystem;

using StringTools;

#if lime_openal
import cpp.Stdlib;

import lime.media.openal.AL;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
#elseif lime_miniaudio
import cpp.Pointer;
import cpp.RawPointer;

import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.media.miniaudio.MAAudioRingBuffer;
import lime.media.miniaudio.MAAudioRingBufferConfig;
#end

/** This class is a video player that uses LibVLC for seamless integration with OpenFL display objects. */
#if lime_miniaudio
@:access(lime.media.AudioBuffer)
#end
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display.BitmapData)
@:haxe.warning("-WDeprecated")
class Video extends Bitmap
{
	/** The media resource locator (MRL). */
	public var mrl(get, never):Null<String>;

	/** Duration of the media in microseconds. */
	public var duration(get, never):Int64;

	/** Statistics related to the media. */
	public var stats(get, never):Null<Stats>;

	/** Indicates whether the media is currently playing. */
	public var isPlaying(get, never):Bool;

	/** Length of the media in miliseconds. */
	public var length(get, never):Int64;

	/** Current time position in the media in miliseconds. */
	public var time(get, set):Int64;

	/** Current playback position as a percentage (0.0 to 1.0). */
	public var position(get, set):Single;

	/** Playback rate of the video. */
	public var rate(get, set):Single;

	/** Volume level (0.0 to 1.0). */
	public var volume(get, set):Float;

	/** Indicates whether seeking is supported. */
	public var isSeekable(get, never):Bool;

	/** Total number of available video tracks. */
	public var videoTrackCount(get, never):Int;

	/** Selected video track. */
	public var videoTrack(get, set):Int;

	/** Total number of available audio tracks. */
	public var audioTrackCount(get, never):Int;

	/** Selected audio track. */
	public var audioTrack(get, set):Int;

	/** Total number of available subtitle tracks. */
	public var spuTrackCount(get, never):Int;

	/** Selected subtitle track. */
	public var spuTrack(get, set):Int;

	/** Event triggered when the media is opening. */
	public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback starts. */
	public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback stops. */
	public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback is paused. */
	public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the end of the media is reached. */
	public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when an error occurs. */
	public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();

	/** Event triggered when a new Elementary Stream (ES) is added. */
	public var onESAdded(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is deleted. */
	public var onESDeleted(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is selected. */
	public var onESSelected(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when the media is corked. */
	public var onCorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media is uncorked. */
	public var onUncorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the time changes. */
	public var onTimeChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the position changes. */
	public var onPositionChanged(default, null):Event<Single->Void> = new Event<Single->Void>();

	/** Event triggered when the length changes. */
	public var onLengthChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the media changes. */
	public var onMediaChanged(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the media metadata changes. */
	public var onMediaMetaChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaParsedChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaSubItemAdded(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaDurationChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaSubItemTreeAdded(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the media format setup is initialized. */
	@:deprecated('onFormatSetup is deprecated, use onVideoFormatSetup instead')
	public var onFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the video format setup is initialized. */
	public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the audio format setup is initialized. */
	public var onAudioFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	@:noCompletion
	private var instance:Null<Instance>;

	@:noCompletion
	private var mediaPlayer:MediaPlayer;

	@:noCompletion
	private var mediaPlayerEvents:MediaPlayerEvents;

	@:noCompletion
	private var mediaEvents:Null<MediaEvents>;

	@:noCompletion
	private var videoOutput:Null<VideoOutput>;

	@:noCompletion
	private var audioOutput:Null<AudioOutput>;

	#if lime_openal
	#if lime_shadow
	@:noCompletion
	private var alUseSOFT_direct_channels:Null<Bool>;
	#end

	@:noCompletion
	private var alSource:Null<ALSource>;

	@:noCompletion
	private var alBufferPool:Null<Array<ALBuffer>>;

	@:noCompletion
	private var alQueuedBuffers:Null<Array<ALBuffer>>;

	@:noCompletion
	private var alSampleRate:Null<Int>;

	@:noCompletion
	private var alFormat:Null<Int>;

	@:noCompletion
	private var alFrameSize:Null<Int>;
	#elseif lime_miniaudio
	@:noCompletion
	private var audioSource:Null<AudioSource>;

	@:noCompletion
	private var audioSourceInitialGain:Float = 1;
	#end

	/**
	 * Initializes a Video object.
	 * 
	 * @param instance (Optional) The instance of LibVLC to be used for this Video object.
	 * @param smoothing Whether or not the object is smoothed when scaled.
	 */
	@:nullSafety(Off)
	public function new(?instance:Instance, smoothing:Bool = true):Void
	{
		super(new BitmapData(1, 1, true, 0x000000), NEVER, smoothing);

		if (instance == null)
		{
			while (Handle.loading)
				Sys.sleep(0.05);

			Handle.init();

			instance = Handle.sharedInstance;
		}

		this.instance = instance;

		this.mediaPlayer = new MediaPlayer(instance);

		this.mediaPlayerEvents = new MediaPlayerEvents(mediaPlayer);

		// I know this looks silly but, for some reason trying to null the instance inside one of the callbacks (for example onEndReached)
		// crashes the whole thing, so by dispatching the events inside the main thread we bypass this issue, obviously this isnt the best solution
		// but it is what it is
		this.mediaPlayerEvents.onOpening = () -> MainLoop.runInMainThread(() -> onOpening.dispatch());
		this.mediaPlayerEvents.onPlaying = () -> MainLoop.runInMainThread(() -> onPlaying.dispatch());
		this.mediaPlayerEvents.onStopped = () -> MainLoop.runInMainThread(() -> onStopped.dispatch());
		this.mediaPlayerEvents.onPaused = () -> MainLoop.runInMainThread(() -> onPaused.dispatch());
		this.mediaPlayerEvents.onEndReached = () -> MainLoop.runInMainThread(() -> onEndReached.dispatch());
		this.mediaPlayerEvents.onEncounteredError = () -> MainLoop.runInMainThread(() -> onEncounteredError.dispatch('Unknown Error'));
		this.mediaPlayerEvents.onCorked = () -> MainLoop.runInMainThread(() -> onCorked.dispatch());
		this.mediaPlayerEvents.onUncorked = () -> MainLoop.runInMainThread(() -> onUncorked.dispatch());
		this.mediaPlayerEvents.onESAdded = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> onESAdded.dispatch(type, id));
		this.mediaPlayerEvents.onESDeleted = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> onESDeleted.dispatch(type, id));
		this.mediaPlayerEvents.onESSelected = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> onESSelected.dispatch(type, id));
		this.mediaPlayerEvents.onTimeChanged = (time:Int64) -> MainLoop.runInMainThread(() -> onTimeChanged.dispatch(time));
		this.mediaPlayerEvents.onPositionChanged = (position:Single) -> MainLoop.runInMainThread(() -> onPositionChanged.dispatch(position));
		this.mediaPlayerEvents.onLengthChanged = (length:Int64) -> MainLoop.runInMainThread(() -> onLengthChanged.dispatch(length));
		this.mediaPlayerEvents.onMediaChanged = (media:Media) -> MainLoop.runInMainThread(() -> onMediaChanged.dispatch(media));

		setupVideo();

		setupAudio();
	}

	/**
	 * Loads a media from the specified location.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function load(location:Location, ?options:Array<String>):Bool
	{
		if (location != null && !(location is Bytes) && (location is String))
		{
			final location:String = cast(location, String);

			if (!location.contains('://'))
			{
				final absolutePath:String = FileSystem.absolutePath(location);

				if (FileSystem.exists(absolutePath))
					return loadInternal(absolutePath, options);
				else if (Assets.exists(location))
				{
					final assetPath:Null<String> = Assets.getPath(location);

					if (assetPath != null)
					{
						if (FileSystem.exists(assetPath) && Path.isAbsolute(assetPath))
							return loadInternal(assetPath, options);
						else if (FileSystem.exists(assetPath) && !Path.isAbsolute(assetPath))
							return loadInternal(FileSystem.absolutePath(assetPath), options);
						else if (!Path.isAbsolute(assetPath))
						{
							try
							{
								final assetBytes:Bytes = Assets.getBytes(location);

								if (assetBytes != null)
									return loadInternal(assetBytes, options);
							}
							catch (e:Dynamic)
								return false;
						}
					}

					return false;
				}
				else
				{
					return false;
				}
			}
		}

		return loadInternal(location, options);
	}

	/**
	 * Precaches a media from the specified location.
	 *
	 * Unlike `load()`, this function temporarily starts playback after loading
	 * the media, causing it to be opened and prepared by the media player so it
	 * can begin playback more quickly later.
	 *
	 * The media is automatically paused once initialization is complete.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function precache(location:Location, ?options:Array<String>):Bool
	{
		if (load(location, options) && play())
		{
			pause();

			return true;
		}

		return false;
	}

	/**
	 * Loads a media subitem from the current media's subitems list at the specified index.
	 * 
	 * @param index The index of the subitem to load.
	 * @param options Additional options to configure the loaded subitem.
	 * @return `true` if the subitem was loaded successfully, `false` otherwise.
	 */
	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return setMediaToMediaPlayer(mediaPlayer.media?.subitems()[index], options);
	}

	/**
	 * Parses the current media item with the specified options.
	 * 
	 * @param parse_flag The parsing option.
	 * @param timeout The timeout in milliseconds.
	 * @return `true` if parsing succeeded, `false` otherwise.
	 */
	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return mediaPlayer.media?.parseWithOptions(parse_flag, timeout) ?? false;
	}

	/** Stops parsing the current media item. */
	public function parseStop():Void
	{
		mediaPlayer.media?.parseStop();
	}

	/**
	 * Adds a slave to the current media player.
	 * 
	 * @param type The slave type.
	 * @param location location of the slave.
	 * @param select `true` if this slave should be selected when it's loaded.
	 * @return `true` on success, `false` otherwise.
	 */
	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		function convertAbsToURL(path:String):String
		{
			#if windows
			return 'file:///${Path.normalize(FileSystem.absolutePath(path))}';
			#else
			return 'file://${Path.normalize(FileSystem.absolutePath(path))}';
			#end
		}

		if (!location.contains('://'))
		{
			final absolutePath:String = FileSystem.absolutePath(location);

			if (FileSystem.exists(absolutePath))
				return mediaPlayer.addSlave(type, convertAbsToURL(location), select);
			else if (Assets.exists(location))
			{
				final assetPath:Null<String> = Assets.getPath(location);

				if (assetPath != null)
				{
					if (FileSystem.exists(assetPath) && Path.isAbsolute(assetPath))
						return mediaPlayer.addSlave(type, convertAbsToURL(assetPath), select);
					else if (FileSystem.exists(assetPath) && !Path.isAbsolute(assetPath))
						return mediaPlayer.addSlave(type, FileSystem.absolutePath(assetPath), select);
				}

				return false;
			}
		}

		return mediaPlayer.addSlave(type, location, select);
	}

	/**
	 * Gets the description of available audio tracks of the current media player.
	 * 
	 * @return The list containing descriptions of available audio tracks.
	 */
	public function getVideoDescription():Array<TrackDescription>
	{
		return mediaPlayer.getVideoDescription();
	}

	/**
	 * Gets the description of available audio tracks of the current media player.
	 * 
	 * @return The list containing descriptions of available audio tracks.
	 */
	public function getAudioDescription():Array<TrackDescription>
	{
		return mediaPlayer.getAudioDescription();
	}

	/**
	 * Gets the description of available available video subtitles of the current media player.
	 * 
	 * @return The list containing descriptions of available available video subtitles.
	 */
	public function getSpuDescription():Array<TrackDescription>
	{
		return mediaPlayer.getSpuDescription();
	}

	/**
	 * Starts playback.
	 * 
	 * @return `true` if playback started successfully, `false` otherwise.
	 */
	public function play():Bool
	{
		return mediaPlayer.play();
	}

	/** Stops playback. */
	public function stop():Void
	{
		mediaPlayer.stop();
	}

	/** Pauses playback. */
	public function pause():Void
	{
		mediaPlayer.pause();
	}

	/** Resumes playback. */
	public function resume():Void
	{
		mediaPlayer.resume();
	}

	/** Toggles the pause state. */
	public function togglePaused():Void
	{
		mediaPlayer.togglePaused();
	}

	/**
	 * Retrieves metadata for the current media item.
	 * 
	 * @param e_meta The metadata type.
	 * @return The metadata value as a string, or `null` if not available.
	 */
	public function getMeta(e_meta:Int):Null<String>
	{
		return mediaPlayer.media?.getMeta(e_meta);
	}

	/**
	 * Sets metadata for the current media item.
	 * 
	 * @param e_meta The metadata type.
	 * @param value The metadata value.
	 */
	public function setMeta(e_meta:Int, value:String):Void
	{
		mediaPlayer.media?.setMeta(e_meta, value);
	}

	/**
	 * Saves the metadata of the current media item.
	 * 
	 * @return `true` if the metadata was saved successfully, `false` otherwise.
	 */
	public function saveMeta():Bool
	{
		return mediaPlayer.media?.saveMeta() ?? false;
	}

	/** Frees the memory that is used to store the Video object. */
	public function dispose():Void
	{
		mediaPlayer.destroy();

		bitmapData.dispose();

		#if lime_openal
		if (alSource != null)
		{
			if (AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.STOPPED)
				AL.sourceStop(alSource);

			if (alBufferPool != null)
			{
				for (alBuffer in AL.sourceUnqueueBuffers(alSource, AL.getSourcei(alSource, AL.BUFFERS_QUEUED)))
					alBufferPool.push(alBuffer);
			}

			AL.deleteSource(alSource);

			alSource = null;
		}

		if (alBufferPool != null)
		{
			AL.deleteBuffers(alBufferPool);
			alBufferPool = null;
		}

		alQueuedBuffers = null;
		#elseif lime_miniaudio
		@:nullSafety(Off)
		if (audioSource != null)
		{
			audioSource.dispose();

			if (audioSource.buffer != null)
			{
				audioSource.buffer.dispose();
				audioSource.buffer = null;
			}

			audioSource = null;
		}
		#end
	}

	@:noCompletion
	private function get_mrl():Null<String>
	{
		return mediaPlayer.media?.mrl;
	}

	@:noCompletion
	private function get_stats():Null<Stats>
	{
		return mediaPlayer.media?.stats;
	}

	@:noCompletion
	private function get_duration():Int64
	{
		return mediaPlayer.media?.duration ?? -1;
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return mediaPlayer.isPlaying;
	}

	@:noCompletion
	private function get_length():Int64
	{
		return mediaPlayer.length;
	}

	@:noCompletion
	private function get_time():Int64
	{
		return mediaPlayer.time;
	}

	@:noCompletion
	private function set_time(value:Int64):Int64
	{
		return mediaPlayer.time = value;
	}

	@:noCompletion
	private function get_position():Single
	{
		return mediaPlayer.position;
	}

	@:noCompletion
	private function set_position(value:Single):Single
	{
		return mediaPlayer.position = value;
	}

	@:noCompletion
	private function get_rate():Single
	{
		return mediaPlayer.rate;
	}

	@:noCompletion
	private function set_rate(value:Single):Single
	{
		return mediaPlayer.rate = value;
	}

	@:noCompletion
	private function get_volume():Float
	{
		#if lime_openal
		return alSource != null ? AL.getSourcef(alSource, AL.GAIN) : 1;
		#elseif lime_miniaudio
		return audioSource != null ? audioSource.gain : audioSourceInitialGain;
		#else
		return 1;
		#end
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		#if lime_openal
		if (alSource != null)
		{
			AL.sourcef(alSource, AL.GAIN, value);
		}
		#elseif lime_miniaudio
		if (audioSource != null)
		{
			audioSource.gain = value;
		}
		else
		{
			audioSourceInitialGain = value;
		}
		#end

		return value;
	}

	@:noCompletion
	private function get_isSeekable():Bool
	{
		return mediaPlayer.isSeekable;
	}

	@:noCompletion
	private function get_videoTrackCount():Int
	{
		return mediaPlayer.videoTrackCount;
	}

	@:noCompletion
	private function get_videoTrack():Int
	{
		return mediaPlayer.videoTrack;
	}

	@:noCompletion
	private function set_videoTrack(value:Int):Int
	{
		return mediaPlayer.videoTrack = value;
	}

	@:noCompletion
	private function get_audioTrackCount():Int
	{
		return mediaPlayer.audioTrackCount;
	}

	@:noCompletion
	private function get_audioTrack():Int
	{
		return mediaPlayer.audioTrack;
	}

	@:noCompletion
	private function set_audioTrack(value:Int):Int
	{
		return mediaPlayer.audioTrack = value;
	}

	@:noCompletion
	private function get_spuTrackCount():Int
	{
		return mediaPlayer.spuTrackCount;
	}

	@:noCompletion
	private function get_spuTrack():Int
	{
		return mediaPlayer.spuTrack;
	}

	@:noCompletion
	private function set_spuTrack(value:Int):Int
	{
		return mediaPlayer.spuTrack = value;
	}

	@:noCompletion
	private override function set_bitmapData(value:BitmapData):BitmapData
	{
		__bitmapData = value;
		__setRenderDirty();
		return __bitmapData;
	}

	@:noCompletion
	private override function __enterFrame(_):Void {}

	@:noCompletion
	private function loadInternal(location:Location, ?options:Array<String>):Bool
	{
		var media:Null<Media> = null;

		if (location != null)
		{
			@:nullSafety(Off)
			{
				if ((location is String))
				{
					if (location.contains('://'))
						media = Media.fromLocation(instance, location);
					else
						media = Media.fromPath(instance, location);
				}
				else if ((location is Bytes))
					media = Media.fromBytes(instance, cast(location, Bytes));
			}
		}

		return setMediaToMediaPlayer(media, options);
	}

	@:noCompletion
	private function setMediaToMediaPlayer(media:Null<Media>, ?options:Array<String>):Bool
	{
		if (media != null)
		{
			if (options != null && options.length > 0)
			{
				for (option in options)
					media.addOption(option);
			}

			// I know this looks silly but, for some reason trying to null the instance inside one of the callbacks (for example onEndReached)
			// crashes the whole thing, so by dispatching the events inside the main thread we bypass this issue, obviously this isnt the best solution
			// but it is what it is
			mediaEvents = new MediaEvents(media);
			mediaEvents.onMetaChanged = (type:Int) -> MainLoop.runInMainThread(() -> onMediaMetaChanged.dispatch(type));
			mediaEvents.onParsedChanged = (status:Int) -> MainLoop.runInMainThread(() -> onMediaParsedChanged.dispatch(status));
			mediaEvents.onSubItemAdded = (child:Media) -> MainLoop.runInMainThread(() -> onMediaSubItemAdded.dispatch(child));
			mediaEvents.onDurationChanged = (duration:Int64) -> MainLoop.runInMainThread(() -> onMediaDurationChanged.dispatch(duration));
			mediaEvents.onSubItemTreeAdded = (item:Media) -> MainLoop.runInMainThread(() -> onMediaSubItemTreeAdded.dispatch(item));

			mediaPlayer.media = media;

			media.destroy();

			return true;
		}

		return false;
	}

	@:noCompletion
	private function setupVideo():Void
	{
		// The rendering is forced to be runned in the mainthread because of issues within openfl and flixel,
		// so rather than having a crash, it would be best to keep it using this,
		// it isnt the end of the world tho since, even with async rendering, the performance woudnt change,
		// we aint losing nothing ¯\(ツ)/¯
		videoOutput = new VideoOutput(mediaPlayer, "RV32", 4);
		videoOutput.onFormatSetup = (width:Int, height:Int) -> MainLoop.runInMainThread(() -> videoOutput_onSetup(width, height));
		videoOutput.onDisplay = (pixels:BytesData) -> MainLoop.runInMainThread(() -> videoOutput_onDisplay(pixels));
	}

	@:noCompletion
	private function videoOutput_onSetup(width:Int, height:Int):Void
	{
		if (videoOutput == null || Lib.current.stage?.context3D == null)
			return;

		if (bitmapData != null && (bitmapData.width == width && bitmapData.height == height))
			return;

		if (bitmapData != null)
			bitmapData.dispose();

		bitmapData = new BitmapData(0, 0, true, 0);

		bitmapData.rect.setTo(0, 0, width, height);

		bitmapData.__texture = new Texture(Lib.current.stage.context3D, width, height);
		bitmapData.__textureContext = bitmapData.__texture.__textureContext;
		bitmapData.__resize(width, height);
		bitmapData.__isValid = true;

		// `onVideoFormatSetup` goes first: `FlxVideoSprite` loads the frame graphic there, and listeners still on the
		// deprecated `onFormatSetup` (sizing the sprite, for example) expect that to have happened already.
		onVideoFormatSetup.dispatch();

		onFormatSetup.dispatch();
	}

	@:noCompletion
	private function videoOutput_onDisplay(pixels:BytesData):Void
	{
		if (bitmapData == null || bitmapData.__texture == null)
			return;

		cast(bitmapData.__texture, Texture).uploadFromTypedArray(UInt8Array.fromBytes(Bytes.ofData(pixels)));

		__setRenderDirty();
	}

	@:noCompletion
	private function setupAudio():Void
	{
		#if lime_openal
		#if lime_shadow
		alUseSOFT_direct_channels ??= AL.isExtensionPresent("AL_SOFT_direct_channels")
			&& AL.isExtensionPresent("AL_SOFT_direct_channels_remix");
		#end
		alSource ??= AL.createSource();
		alBufferPool ??= AL.genBuffers(64);
		alQueuedBuffers ??= [];

		#if lime_shadow
		if (alUseSOFT_direct_channels == true)
		{
			AL.sourcei(alSource, AL.DIRECT_CHANNELS_SOFT, AL.REMIX_UNMATCHED_SOFT);
		}
		#end
		#end

		audioOutput = new AudioOutput(mediaPlayer);
		audioOutput.onMapFormat = audioOutput_onMapFormat;
		audioOutput.onMapChannels = audioOutput_onMapChannels;
		audioOutput.onMapRate = audioOutput_onMapRate;
		audioOutput.onFormatSetup = audioOutput_onFormatSetup;
		audioOutput.onPlay = audioOutput_onPlay;
		audioOutput.onPause = audioOutput_onPause;
		audioOutput.onResume = audioOutput_onResume;
		audioOutput.onFlush = audioOutput_onFlush;
	}

	@:noCompletion
	private function audioOutput_onMapFormat(format:String):String
	{
		#if (lime_openal || lime_miniaudio)
		return 'S16N';
		#else
		return format;
		#end
	}

	@:noCompletion
	private function audioOutput_onMapChannels(channels:Int):Int
	{
		#if lime_openal
		return channels == 1 ? 1 : 2;
		#else
		return channels;
		#end
	}

	@:noCompletion
	private function audioOutput_onMapRate(rate:Int):Int
	{
		return rate;
	}

	@:noCompletion
	private function audioOutput_onFormatSetup(format:String, rate:Int, channels:Int):Bool
	{
		#if lime_openal
		alSampleRate = rate;

		switch (channels)
		{
			case 1:
				alFormat = AL.getEnumValue('AL_FORMAT_MONO16');
			case 2:
				alFormat = AL.getEnumValue('AL_FORMAT_STEREO16');
		}

		alFrameSize = Stdlib.sizeof(cpp.Int16) * channels;

		return true;
		#elseif lime_miniaudio
		@:nullSafety(Off)
		if (audioSource != null)
		{
			audioSource.dispose();

			if (audioSource.buffer != null)
			{
				audioSource.buffer.dispose();
				audioSource.buffer = null;
			}

			audioSource = null;
		}

		final ringBufferConfig:MAAudioRingBufferConfig = MAAudioRingBufferConfig.init(S16, channels, rate, rate * 2);

		final ringBuffer:MAAudioRingBuffer = MAAudioRingBuffer.init(ringBufferConfig);

		if (ringBuffer != null)
		{
			audioSource = new AudioSource();

			audioSource.buffer = createAudioBuffer(ringBuffer, ringBufferConfig);

			audioSource.init();

			audioSource.gain = audioSourceInitialGain;

			onAudioFormatSetup.dispatch();

			return true;
		}

		return false;
		#else
		return false;
		#end
	}

	#if lime_miniaudio
	@:noCompletion
	private function createAudioBuffer(ringBuffer:MAAudioRingBuffer, ringBufferConfig:MAAudioRingBufferConfig):AudioBuffer
	{
		final audioBuffer:AudioBuffer = new AudioBuffer();

		audioBuffer.frames = ringBuffer.get_length_in_pcm_frames();

		audioBuffer.sampleRate = ringBufferConfig.sampleRate;
		audioBuffer.channels = ringBufferConfig.channels;
		audioBuffer.format = ringBufferConfig.format;

		audioBuffer.__srcMAAudioRingBuffer = ringBuffer;

		return audioBuffer;
	}
	#end

	@:noCompletion
	private function audioOutput_onPlay(samples:BytesData):Void
	{
		#if lime_openal
		if (alSource != null && alBufferPool != null && alQueuedBuffers != null && alFormat != null && alFrameSize != null && alSampleRate != null)
		{
			final processed:Int = AL.getSourcei(alSource, AL.BUFFERS_PROCESSED);

			if (processed > 0)
			{
				final alUnqueuedBuffers:Array<ALBuffer> = AL.sourceUnqueueBuffers(alSource, processed);

				for (alBuffer in alUnqueuedBuffers)
				{
					alBufferPool.push(alBuffer);
				}

				alQueuedBuffers.splice(0, processed);
			}

			var alBuffer:Null<ALBuffer> = alBufferPool.shift();

			alBuffer ??= AL.createBuffer();

			if (alBuffer != null)
			{
				AL.bufferData(alBuffer, alFormat, UInt8Array.fromBytes(Bytes.ofData(samples)), samples.length * alFrameSize, alSampleRate);

				AL.sourceQueueBuffer(alSource, alBuffer);

				alQueuedBuffers.push(alBuffer);

				if (AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.PLAYING)
					AL.sourcePlay(alSource);
			}
		}
		#elseif lime_miniaudio
		if (audioSource != null && audioSource.buffer?.__srcMAAudioRingBuffer != null)
		{
			audioSource.buffer.__srcMAAudioRingBuffer.write_pcm_frames(Pointer.ofArray(samples), samples.length);

			if (audioSource != null && !audioSource.playing)
			{
				audioSource.play();
			}
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onPause():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.PAUSED)
		{
			AL.sourcePause(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null && audioSource.playing)
		{
			audioSource.pause();
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onResume():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) == AL.PAUSED)
		{
			AL.sourcePlay(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null && !audioSource.playing)
		{
			audioSource.play();
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onFlush():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.STOPPED)
		{
			AL.sourceStop(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null)
		{
			if (audioSource.playing)
			{
				audioSource.pause();
			}

			if (audioSource.buffer?.__srcMAAudioRingBuffer != null)
			{
				// When we are changing the time of the LibVLC media player this function is called,
				// if we dont drain the audio frames currently present,
				// the audio will start to become glitchy.
				final frameCount:Int = audioSource.buffer.__srcMAAudioRingBuffer.get_length_in_pcm_frames();

				if (frameCount > 0)
				{
					final mappedBuffer:RawPointer<cpp.Void> = untyped NULL;

					final mappedFrameCount:Int = audioSource.buffer.__srcMAAudioRingBuffer.map_consume(frameCount,
						Pointer.fromRaw(RawPointer.addressOf(mappedBuffer)));

					if (mappedFrameCount > 0)
						audioSource.buffer.__srcMAAudioRingBuffer.unmap_consume(mappedFrameCount);
				}
			}
		}
		#end
	}
}
#elseif openfl
import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.BytesData;

import hxvlc.impl.Instance;
import hxvlc.impl.Media;
import hxvlc.impl.Stats;
import hxvlc.impl.TrackDescription;
import hxvlc.openfl.Location;

import lime.app.Event;
import lime.utils.UInt8Array;

import openfl.Lib;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.events.Event as OpenFLEvent;
import openfl.utils.Assets;

import sys.FileSystem;

using StringTools;

/**
 * This class is a video player that uses the browser's video decoder on the web, where LibVLC does not run.
 * It plays the media in a hidden `<video>` element and copies every new frame into its `BitmapData`.
 */
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display.BitmapData)
@:cppFileCode("
#include <emscripten.h>

EM_JS_DEPS(hxvlc_web, \"$UTF8ToString,$WebGPU\");

EM_JS(int, hxvlc_web_create, (), {
	var videos = Module.hxvlcVideos || (Module.hxvlcVideos = [null]);
	var video = document.createElement(\"video\");
	video.playsInline = true;
	video.preload = \"auto\";
	var entry = { video: video, events: [], url: null, frame: false, canvas: null, context: null, started: false, stopped: false, copying: false, ready: null, spare: null };
	var push = function(code) { entry.events.push(code); };
	video.addEventListener(\"loadstart\", function() { push(1); });
	video.addEventListener(\"playing\", function() { push(2); });
	video.addEventListener(\"pause\", function() { if (!video.ended && !entry.stopping) push(4); });
	video.addEventListener(\"ended\", function() { push(5); });
	video.addEventListener(\"error\", function() { push(6); });
	video.addEventListener(\"durationchange\", function() { push(7); });
	video.addEventListener(\"timeupdate\", function() { push(8); });
	video.addEventListener(\"loadedmetadata\", function() { push(9); });
	if (video.requestVideoFrameCallback)
	{
		var onFrame = function() { entry.frame = true; video.requestVideoFrameCallback(onFrame); };
		video.requestVideoFrameCallback(onFrame);
	}
	videos.push(entry);
	return videos.length - 1;
});

EM_JS(void, hxvlc_web_set_source, (int id, const char *url, const char *path, const unsigned char *data, int length), {
	var entry = Module.hxvlcVideos[id];
	if (entry.url) URL.revokeObjectURL(entry.url);
	entry.url = null;
	if (url)
	{
		entry.video.src = UTF8ToString(url);
	}
	else
	{
		var bytes = path ? FS.readFile(UTF8ToString(path)) : HEAPU8.slice(data, data + length);
		entry.url = URL.createObjectURL(new Blob([bytes]));
		entry.video.src = entry.url;
	}
	entry.video.load();
});

EM_JS(int, hxvlc_web_event, (int id), {
	var entry = Module.hxvlcVideos[id];
	return entry.events.length > 0 ? entry.events.shift() : 0;
});

EM_JS(int, hxvlc_web_width, (int id), { return Module.hxvlcVideos[id].video.videoWidth; });
EM_JS(int, hxvlc_web_height, (int id), { return Module.hxvlcVideos[id].video.videoHeight; });
EM_JS(int, hxvlc_web_gpu, (), { return Module.preinitializedWebGPUDevice ? 1 : 0; });

EM_JS(int, hxvlc_web_frame, (int id, unsigned char *pixels, int width, int height), {
	var entry = Module.hxvlcVideos[id];
	var video = entry.video;
	if (!entry.started) return 0;
	if (video.readyState < 2) return 0;
	var size = width * height * 4;
	var copied = 0;
	if (entry.ready)
	{
		if (entry.ready.length == size)
		{
			HEAPU8.set(entry.ready, pixels);
			copied = 1;
		}
		entry.spare = entry.ready;
		entry.ready = null;
	}
	if (video.requestVideoFrameCallback)
	{
		if (!entry.frame) return copied;
		entry.frame = false;
	}
	if (entry.async === undefined) entry.async = typeof VideoFrame != \"undefined\" && typeof createImageBitmap != \"undefined\";
	if (entry.async)
	{
		if (entry.copying)
		{
			entry.frame = true;
			return copied;
		}
		entry.copying = true;
		createImageBitmap(video, { resizeWidth: width, resizeHeight: height }).then(function(bitmap) {
			var frame = new VideoFrame(bitmap, { timestamp: 0 });
			bitmap.close();
			var buffer = entry.spare && entry.spare.length == size ? entry.spare : new Uint8Array(size);
			entry.spare = null;
			return frame.copyTo(buffer, { format: \"RGBA\" }).then(function() {
				frame.close();
				entry.ready = buffer;
			}, function(error) {
				frame.close();
				throw error;
			});
		}).catch(function() {
			entry.async = false;
			entry.frame = true;
		}).finally(function() {
			entry.copying = false;
		});
		return copied;
	}
	if (!entry.canvas || entry.canvas.width != width || entry.canvas.height != height)
	{
		entry.canvas = new OffscreenCanvas(width, height);
		entry.context = entry.canvas.getContext(\"2d\", { willReadFrequently: true });
	}
	entry.context.drawImage(video, 0, 0, width, height);
	HEAPU8.set(entry.context.getImageData(0, 0, width, height).data, pixels);
	return 1;
});

EM_JS(int, hxvlc_web_frame_gpu, (int id, double texture, int width, int height), {
	var entry = Module.hxvlcVideos[id];
	var video = entry.video;
	var device = Module.preinitializedWebGPUDevice;
	if (!texture || !device || entry.gpu === false || video.videoWidth != width || video.videoHeight != height) return -1;
	if (!entry.started || video.readyState < 2) return 0;
	if (video.requestVideoFrameCallback)
	{
		if (!entry.frame) return 0;
		entry.frame = false;
	}
	device.pushErrorScope(\"validation\");
	try
	{
		device.queue.copyExternalImageToTexture({ source: video }, { texture: WebGPU.getJsObject(texture) }, [width, height]);
	}
	catch (error)
	{
		entry.gpu = false;
	}
	device.popErrorScope().then(function(error) {
		if (error)
		{
			entry.gpu = false;
			entry.frame = true;
		}
	});
	if (entry.gpu === false)
	{
		entry.frame = true;
		return -1;
	}
	return 1;
});

EM_JS(void, hxvlc_web_play, (int id), {
	var entry = Module.hxvlcVideos[id];
	entry.stopping = false;
	entry.started = true;
	entry.stopped = false;
	entry.frame = true;
	var promise = entry.video.play();
	if (promise) promise.catch(function(error) { if (error.name != \"AbortError\") entry.events.push(6); });
});

EM_JS(void, hxvlc_web_pause, (int id), { Module.hxvlcVideos[id].video.pause(); });

EM_JS(void, hxvlc_web_resume, (int id), {
	var entry = Module.hxvlcVideos[id];
	if (!entry.started || entry.stopped || entry.video.ended || !entry.video.paused) return;
	entry.stopping = false;
	var promise = entry.video.play();
	if (promise) promise.catch(function(error) { if (error.name != \"AbortError\") entry.events.push(6); });
});

EM_JS(void, hxvlc_web_stop, (int id), {
	var entry = Module.hxvlcVideos[id];
	entry.stopping = true;
	entry.stopped = true;
	entry.ready = null;
	entry.video.pause();
	if (entry.video.readyState > 0) entry.video.currentTime = 0;
	entry.events.push(3);
});

EM_JS(double, hxvlc_web_get, (int id, int what), {
	var video = Module.hxvlcVideos[id].video;
	switch (what)
	{
		case 0: return video.currentTime * 1000;
		case 1: return isFinite(video.duration) ? video.duration * 1000 : -1;
		case 2: return video.playbackRate;
		case 3: return !video.paused && !video.ended ? 1 : 0;
		case 4: return isFinite(video.duration) && video.seekable.length > 0 ? 1 : 0;
	}
	return 0;
});

EM_JS(void, hxvlc_web_set, (int id, int what, double value), {
	var video = Module.hxvlcVideos[id].video;
	switch (what)
	{
		case 0: if (video.readyState > 0) video.currentTime = value / 1000; break;
		case 2: video.playbackRate = value; break;
		case 5: video.volume = Math.min(Math.max(value, 0), 1); break;
	}
});

EM_JS(void, hxvlc_web_dispose, (int id), {
	var entry = Module.hxvlcVideos[id];
	entry.video.pause();
	entry.video.removeAttribute(\"src\");
	entry.video.load();
	if (entry.url) URL.revokeObjectURL(entry.url);
	Module.hxvlcVideos[id] = null;
});
")
@:haxe.warning("-WDeprecated")
class Video extends Bitmap
{
	/**
	 * Caps the height of the frame that is copied to the GPU on the web, `0` keeps the video's own size.
	 * Without WebGPU every frame is read back from the browser's decoder, so a smaller value makes large videos much cheaper.
	 * WebGPU copies frames on the GPU and ignores it.
	 * Set it before loading a media.
	 */
	public static var webMaxHeight:Int = 0;

	/** The media resource locator (MRL). */
	public var mrl(get, never):Null<String>;

	/** Duration of the media in milliseconds. */
	public var duration(get, never):Int64;

	/** Statistics related to the media, which the browser does not provide. */
	public var stats(get, never):Null<Stats>;

	/** Indicates whether the media is currently playing. */
	public var isPlaying(get, never):Bool;

	/** Length of the media in milliseconds. */
	public var length(get, never):Int64;

	/** Current time position in the media in milliseconds. */
	public var time(get, set):Int64;

	/** Current playback position as a percentage (0.0 to 1.0). */
	public var position(get, set):Single;

	/** Playback rate of the media. */
	public var rate(get, set):Single;

	/** Volume of the media, from 0 to 1. */
	public var volume(get, set):Float;

	/** Indicates whether seeking is supported. */
	public var isSeekable(get, never):Bool;

	/** Total number of available video tracks. */
	public var videoTrackCount(get, never):Int;

	/** Selected video track. */
	public var videoTrack(get, set):Int;

	/** Total number of available audio tracks. */
	public var audioTrackCount(get, never):Int;

	/** Selected audio track. */
	public var audioTrack(get, set):Int;

	/** Total number of available subtitle tracks. */
	public var spuTrackCount(get, never):Int;

	/** Selected subtitle track. */
	public var spuTrack(get, set):Int;

	/** Event triggered when the media is opening. */
	public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback starts. */
	public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback stops. */
	public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback is paused. */
	public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the end of the media is reached. */
	public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when an error occurs. */
	public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();

	/** Event triggered when a new elementary stream is added. */
	public var onESAdded(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an elementary stream is deleted. */
	public var onESDeleted(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an elementary stream is selected. */
	public var onESSelected(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when the media player is corked. */
	public var onCorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media player is uncorked. */
	public var onUncorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the time changes. */
	public var onTimeChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the position changes. */
	public var onPositionChanged(default, null):Event<Single->Void> = new Event<Single->Void>();

	/** Event triggered when the length changes. */
	public var onLengthChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the media changes. */
	public var onMediaChanged(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the media metadata changes. */
	public var onMediaMetaChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaParsedChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when a media sub-item is added. */
	public var onMediaSubItemAdded(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the duration of the media changes. */
	public var onMediaDurationChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when a media sub-item tree is added. */
	public var onMediaSubItemTreeAdded(default, null):Event<Media->Void> = new Event<Media->Void>();

	/** Event triggered when the format setup is initialized. */
	@:deprecated("onFormatSetup is deprecated, use onVideoFormatSetup instead")
	public var onFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the video format setup is initialized. */
	public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the audio format setup is initialized. */
	public var onAudioFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	@:noCompletion
	private var id:Int;

	@:noCompletion
	private var currentMrl:Null<String>;

	@:noCompletion
	private var pixels:Null<Bytes>;

	@:noCompletion
	private var pixelsArray:Null<UInt8Array>;

	@:noCompletion
	private var currentVolume:Float = 1;

	/**
	 * Initializes a Video object.
	 *
	 * @param instance Unused on the web.
	 * @param smoothing Whether or not the object is smoothed when scaled.
	 */
	public function new(?instance:Instance, smoothing:Bool = true):Void
	{
		super(new BitmapData(1, 1, true, 0x000000), NEVER, smoothing);

		id = untyped __cpp__('hxvlc_web_create()');

		Lib.current.stage.addEventListener(OpenFLEvent.ENTER_FRAME, webUpdate);
	}

	/**
	 * Loads a media from the specified location.
	 *
	 * @param location The location of the media file or stream.
	 * @param options Unused on the web.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function load(location:Location, ?options:Array<String>):Bool
	{
		if (location == null)
			return false;

		if ((location is Bytes))
		{
			final bytes:Bytes = cast(location, Bytes);
			final data:BytesData = bytes.getData();

			untyped __cpp__('hxvlc_web_set_source({0}, nullptr, nullptr, (const unsigned char *){1}->GetBase(), {2})', id, data, bytes.length);

			currentMrl = null;

			return true;
		}

		final location:String = cast(location, String);

		if (location.contains('://'))
			untyped __cpp__('hxvlc_web_set_source({0}, {1}.utf8_str(), nullptr, nullptr, 0)', id, location);
		else if (FileSystem.exists(location))
			untyped __cpp__('hxvlc_web_set_source({0}, nullptr, {1}.utf8_str(), nullptr, 0)', id, location);
		else if (Assets.exists(location))
		{
			final url:String = Assets.getPath(location) ?? location;

			untyped __cpp__('hxvlc_web_set_source({0}, {1}.utf8_str(), nullptr, nullptr, 0)', id, url);
		}
		else
			return false;

		currentMrl = location;

		return true;
	}

	/**
	 * Loads a media and gets it ready to play, paused.
	 *
	 * @param location The location of the media file or stream.
	 * @param options Unused on the web.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function precache(location:Location, ?options:Array<String>):Bool
	{
		return load(location, options);
	}

	/** Sub-items are not available on the web. */
	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return false;
	}

	/** Parsing is not available on the web. */
	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return false;
	}

	/** Parsing is not available on the web. */
	public function parseStop():Void {}

	/** Slaves are not available on the web. */
	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		return false;
	}

	/** Track descriptions are not available on the web. */
	public function getVideoDescription():Array<TrackDescription>
	{
		return [];
	}

	/** Track descriptions are not available on the web. */
	public function getAudioDescription():Array<TrackDescription>
	{
		return [];
	}

	/** Track descriptions are not available on the web. */
	public function getSpuDescription():Array<TrackDescription>
	{
		return [];
	}

	/**
	 * Starts playback.
	 *
	 * @return `true` if playback started successfully, `false` otherwise.
	 */
	public function play():Bool
	{
		untyped __cpp__('hxvlc_web_play({0})', id);

		return true;
	}

	/** Stops playback. */
	public function stop():Void
	{
		untyped __cpp__('hxvlc_web_stop({0})', id);
	}

	/** Pauses playback. */
	public function pause():Void
	{
		untyped __cpp__('hxvlc_web_pause({0})', id);
	}

	/** Resumes playback. */
	public function resume():Void
	{
		untyped __cpp__('hxvlc_web_resume({0})', id);
	}

	/** Toggles the pause state. */
	public function togglePaused():Void
	{
		if (isPlaying)
			pause();
		else
			resume();
	}

	/** Metadata is not available on the web. */
	public function getMeta(e_meta:Int):Null<String>
	{
		return null;
	}

	/** Metadata is not available on the web. */
	public function setMeta(e_meta:Int, value:String):Void {}

	/** Metadata is not available on the web. */
	public function saveMeta():Bool
	{
		return false;
	}

	/** Frees the memory that is used to store the Video object. */
	public function dispose():Void
	{
		Lib.current.stage.removeEventListener(OpenFLEvent.ENTER_FRAME, webUpdate);

		if (id > 0)
		{
			untyped __cpp__('hxvlc_web_dispose({0})', id);

			id = 0;
		}

		pixels = null;
		pixelsArray = null;

		bitmapData.dispose();
	}

	@:noCompletion
	private function webUpdate(_:OpenFLEvent):Void
	{
		if (id <= 0)
			return;

		var event:Int = untyped __cpp__('hxvlc_web_event({0})', id);

		while (event != 0)
		{
			switch (event)
			{
				case 1:
					onOpening.dispatch();
				case 2:
					onPlaying.dispatch();
				case 3:
					onStopped.dispatch();
				case 4:
					onPaused.dispatch();
				case 5:
					onEndReached.dispatch();
				case 6:
					onEncounteredError.dispatch('The browser could not play the media');
				case 7:
					onLengthChanged.dispatch(length);
					onMediaDurationChanged.dispatch(duration);
				case 8:
					onTimeChanged.dispatch(time);
					onPositionChanged.dispatch(position);
				case 9:
					var frameWidth:Int = untyped __cpp__('hxvlc_web_width({0})', id);
					var frameHeight:Int = untyped __cpp__('hxvlc_web_height({0})', id);

					if (webMaxHeight > 0 && frameHeight > webMaxHeight && untyped __cpp__('hxvlc_web_gpu()') == 0)
					{
						frameWidth = Std.int(frameWidth * webMaxHeight / frameHeight);
						frameHeight = webMaxHeight;
					}

					setupFrame(frameWidth, frameHeight);
			}

			if (id <= 0)
				return;

			event = untyped __cpp__('hxvlc_web_event({0})', id);
		}

		if (bitmapData != null && bitmapData.__texture != null && bitmapData.__texture.__context.isBGFX)
		{
			final texture:Float = bitmapData.__texture.__context.bgfx.getInternalTexture(bitmapData.__texture.__textureID);
			final copied:Int = untyped __cpp__('hxvlc_web_frame_gpu({0}, {1}, {2}, {3})', id, texture, bitmapData.width, bitmapData.height);

			if (copied >= 0)
			{
				if (copied > 0)
					__setRenderDirty();

				return;
			}
		}

		if (pixels != null && pixelsArray != null && bitmapData != null && bitmapData.__texture != null)
		{
			final copied:Int = untyped __cpp__('hxvlc_web_frame({0}, (unsigned char *){1}->GetBase(), {2}, {3})', id, pixels.getData(),
				bitmapData.width, bitmapData.height);

			if (copied != 0)
			{
				cast(bitmapData.__texture, Texture).uploadFromTypedArray(pixelsArray);

				__setRenderDirty();
			}
		}
	}

	@:noCompletion
	private function setupFrame(width:Int, height:Int):Void
	{
		if (width <= 0 || height <= 0 || Lib.current.stage?.context3D == null)
			return;

		if (bitmapData != null && bitmapData.__texture != null && bitmapData.width == width && bitmapData.height == height)
			return;

		if (bitmapData != null)
			bitmapData.dispose();

		bitmapData = new BitmapData(0, 0, true, 0);

		bitmapData.rect.setTo(0, 0, width, height);

		bitmapData.__texture = new Texture(Lib.current.stage.context3D, width, height, RGBA);
		bitmapData.__textureContext = bitmapData.__texture.__textureContext;
		bitmapData.__resize(width, height);
		bitmapData.__isValid = true;

		pixels = Bytes.alloc(width * height * 4);
		pixelsArray = UInt8Array.fromBytes(pixels);

		onVideoFormatSetup.dispatch();

		onFormatSetup.dispatch();
	}

	@:noCompletion
	private override function __enterFrame(_):Void {}

	@:noCompletion
	private function getNumber(what:Int):Float
	{
		return id > 0 ? untyped __cpp__('hxvlc_web_get({0}, {1})', id, what) : 0;
	}

	@:noCompletion
	private function setNumber(what:Int, value:Float):Void
	{
		if (id > 0)
			untyped __cpp__('hxvlc_web_set({0}, {1}, {2})', id, what, value);
	}

	@:noCompletion
	private function get_mrl():Null<String>
	{
		return currentMrl;
	}

	@:noCompletion
	private function get_stats():Null<Stats>
	{
		return null;
	}

	@:noCompletion
	private function get_duration():Int64
	{
		return Int64.fromFloat(Math.max(getNumber(1), -1));
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return getNumber(3) != 0;
	}

	@:noCompletion
	private function get_length():Int64
	{
		return Int64.fromFloat(Math.max(getNumber(1), -1));
	}

	@:noCompletion
	private function get_time():Int64
	{
		return Int64.fromFloat(getNumber(0));
	}

	@:noCompletion
	private function set_time(value:Int64):Int64
	{
		setNumber(0, Int64.toInt(value));

		return value;
	}

	@:noCompletion
	private function get_position():Single
	{
		final length:Float = getNumber(1);

		return length > 0 ? getNumber(0) / length : 0;
	}

	@:noCompletion
	private function set_position(value:Single):Single
	{
		final length:Float = getNumber(1);

		if (length > 0)
			setNumber(0, value * length);

		return value;
	}

	@:noCompletion
	private function get_rate():Single
	{
		return getNumber(2);
	}

	@:noCompletion
	private function set_rate(value:Single):Single
	{
		setNumber(2, value);

		return value;
	}

	@:noCompletion
	private function get_volume():Float
	{
		return currentVolume;
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		setNumber(5, value);

		return currentVolume = value;
	}

	@:noCompletion
	private function get_isSeekable():Bool
	{
		return getNumber(4) != 0;
	}

	@:noCompletion
	private function get_videoTrackCount():Int
	{
		return 1;
	}

	@:noCompletion
	private function get_videoTrack():Int
	{
		return 0;
	}

	@:noCompletion
	private function set_videoTrack(value:Int):Int
	{
		return value;
	}

	@:noCompletion
	private function get_audioTrackCount():Int
	{
		return 1;
	}

	@:noCompletion
	private function get_audioTrack():Int
	{
		return 0;
	}

	@:noCompletion
	private function set_audioTrack(value:Int):Int
	{
		return value;
	}

	@:noCompletion
	private function get_spuTrackCount():Int
	{
		return 0;
	}

	@:noCompletion
	private function get_spuTrack():Int
	{
		return -1;
	}

	@:noCompletion
	private function set_spuTrack(value:Int):Int
	{
		return value;
	}
}
#end
